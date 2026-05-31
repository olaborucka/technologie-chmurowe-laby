const fs = require('fs');
const { Pool } = require('pg');
const { createClient } = require('redis');

function readSecret(name) {
  try { return fs.readFileSync(`/run/secrets/${name}`, 'utf8').trim(); }
  catch { return process.env[name.toUpperCase().replace(/-/g, '_')] || ''; }
}

const pool = new Pool({
  host:     process.env.POSTGRES_HOST || 'postgres',
  port:     parseInt(process.env.POSTGRES_PORT || '5432'),
  database: process.env.POSTGRES_DB   || 'products',
  user:     readSecret('db_user'),
  password: readSecret('db_password'),
});

const redis = createClient({ url: process.env.REDIS_URL || 'redis://redis:6379' });
redis.on('error', err => console.error('[worker][Redis]', err.message));

async function processJobs() {
  while (true) {
    try {
      const result = await pool.query('SELECT COUNT(*) FROM items');
      console.log(`[worker] ${new Date().toISOString()} – items in DB: ${result.rows[0].count}`);
      const keys = await redis.keys('api:*');
      console.log(`[worker] Redis cache keys: ${keys.length > 0 ? keys.join(', ') : '(none)'}`);
    } catch (err) {
      console.error('[worker] Error:', err.message);
    }
    await new Promise(r => setTimeout(r, 10000));
  }
}

async function main() {
  await redis.connect();
  console.log('[worker] Background processor started.');
  await processJobs();
}

main().catch(err => { console.error('[worker] Fatal:', err.message); process.exit(1); });
