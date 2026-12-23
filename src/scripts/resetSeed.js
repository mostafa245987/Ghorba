require('dotenv').config();
const { initDb, DB_PATH } = require('../config/db');

initDb({ forceReset: true });
console.log(`✅ Database reset & seeded at ${DB_PATH}`);
