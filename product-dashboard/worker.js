// worker.js – kontener tła przetwarzający zadania bez dostępu z zewnątrz
const { Pool } = require('pg');
const { createClient } = require('redis');

const pool = new Pool({
  host:     process.env.POSTGRES_HOST     || 'postgres',
  port:     parseInt(process.env.POSTGRES_PORT || '5432'),
  database: process.env.POSTGRES_DB       || 'products',
  user:     process.env.POSTGRES_USER     || 'postgres',
  password: process.env.POSTGRES_PASSWORD || 'postgres',
});

const redis = createClient({
  socket: {
    host: process.env.REDIS_HOST || 'redis',
    port: parseInt(process.env.REDIS_PORT || '6379'),
  },
});
redis.on('error', err => console.error('[worker][Redis]', err.message));

async function processJobs() {
  while (true) {
    try {
      const result = await pool.query('SELECT COUNT(*) FROM items');
      const count = result.rows[0].count;
      console.log(`[worker] ${new Date().toISOString()} – items in DB: ${count}`);

      // Symulacja czyszczenia przestarzałych wpisów cache
      const keys = await redis.keys('api:*');
      console.log(`[worker] Redis cache keys: ${keys.length > 0 ? keys.join(', ') : '(none)'}`);
    } catch (err) {
      console.error('[worker] Error:', err.message);
    }
    await new Promise(r => setTimeout(r, 10000));
  }
}

async function main() {
  console.log('[worker] Connecting to Redis...');
  await redis.connect();
  console.log('[worker] Starting background job processor...');
  await processJobs();
}

main().catch(err => { console.error('[worker] Fatal:', err.message); process.exit(1); });
