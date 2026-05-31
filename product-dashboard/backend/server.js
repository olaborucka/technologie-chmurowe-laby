const express = require('express');
const os = require('os');
const fs = require('fs');
const { Pool } = require('pg');
const { createClient } = require('redis');

// ── Odczyt sekretów Docker z /run/secrets/ (z fallback na zmienną env) ───────
function readSecret(name) {
  try { return fs.readFileSync(`/run/secrets/${name}`, 'utf8').trim(); }
  catch { return process.env[name.toUpperCase().replace(/-/g, '_')] || ''; }
}

// ── Odczyt pliku konfiguracyjnego (Compose config) ────────────────────────────
let appConfig = { cachePrefix: 'api:', requestTimeout: 5000, logLevel: 'info' };
try {
  appConfig = JSON.parse(fs.readFileSync('/app/app.config.json', 'utf8'));
  console.log('[config] app.config.json loaded:', JSON.stringify(appConfig));
} catch { console.log('[config] app.config.json not found – using defaults'); }

const PORT = parseInt(process.env.BACKEND_PORT || '3000');

// ── PostgreSQL – user i password z sekretów ───────────────────────────────────
const pool = new Pool({
  host:     process.env.POSTGRES_HOST || 'postgres',
  port:     parseInt(process.env.POSTGRES_PORT || '5432'),
  database: process.env.POSTGRES_DB   || 'products',
  user:     readSecret('db_user'),
  password: readSecret('db_password'),
});

// ── Redis – połączenie przez REDIS_URL ────────────────────────────────────────
const redis = createClient({ url: process.env.REDIS_URL || 'redis://redis:6379' });
redis.on('error', err => console.error('[Redis]', err.message));

// ── App ───────────────────────────────────────────────────────────────────────
const app = express();
app.use(express.json());

let requestsHandled = 0;
app.use((req, res, next) => {
  requestsHandled++;
  res.set('X-Instance-Id', os.hostname());
  next();
});

// ── GET /health ───────────────────────────────────────────────────────────────
app.get('/health', async (req, res) => {
  let postgres = 'ok';
  let redisStatus = 'ok';
  try { await pool.query('SELECT 1'); } catch { postgres = 'error'; }
  try { await redis.ping(); } catch { redisStatus = 'error'; }
  const status = postgres === 'ok' && redisStatus === 'ok' ? 'ok' : 'degraded';
  res.json({ status, uptime: process.uptime(), postgres, redis: redisStatus, port: PORT });
});

// ── GET /api/items ────────────────────────────────────────────────────────────
app.get('/api/items', async (req, res) => {
  try {
    const result = await pool.query('SELECT * FROM items ORDER BY id');
    res.json(result.rows);
  } catch (err) { res.status(500).json({ error: err.message }); }
});

// ── POST /api/items ───────────────────────────────────────────────────────────
app.post('/api/items', async (req, res) => {
  try {
    const { name } = req.body;
    const result = await pool.query('INSERT INTO items (name) VALUES ($1) RETURNING *', [name]);
    res.status(201).json(result.rows[0]);
  } catch (err) { res.status(500).json({ error: err.message }); }
});

// ── GET /api/stats (cache Redis, TTL 10 s) ────────────────────────────────────
const STATS_KEY = `${appConfig.cachePrefix || 'api:'}stats`;
const STATS_TTL = 10;

app.get('/api/stats', async (req, res) => {
  try {
    const cached = await redis.get(STATS_KEY);
    if (cached) { res.set('X-Cache', 'HIT'); return res.json(JSON.parse(cached)); }
  } catch { /* ignoruj */ }

  try {
    const result = await pool.query('SELECT COUNT(*) FROM items');
    const stats = {
      productCount: parseInt(result.rows[0].count, 10),
      instanceId: os.hostname(), port: PORT,
      requestsHandled, serverTime: new Date().toISOString(), uptime: process.uptime(),
    };
    try { await redis.setEx(STATS_KEY, STATS_TTL, JSON.stringify(stats)); } catch {}
    res.set('X-Cache', 'MISS');
    res.json(stats);
  } catch (err) { res.status(500).json({ error: err.message }); }
});

// ── Inicjalizacja ─────────────────────────────────────────────────────────────
async function init() {
  await redis.connect();
  console.log('[Redis] Connected');
  for (let i = 1; i <= 10; i++) {
    try {
      await pool.query(`CREATE TABLE IF NOT EXISTS items (id SERIAL PRIMARY KEY, name TEXT NOT NULL)`);
      console.log('[PostgreSQL] Table ready');
      return;
    } catch (err) {
      console.log(`[PostgreSQL] Not ready (attempt ${i}/10): ${err.message}`);
      await new Promise(r => setTimeout(r, 2000));
    }
  }
  throw new Error('PostgreSQL unavailable after 10 attempts');
}

init()
  .then(() => app.listen(PORT, () => console.log(`Backend listening on port ${PORT}`)))
  .catch(err => { console.error('Init failed:', err.message); process.exit(1); });
