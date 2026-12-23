const fs = require('fs');
const path = require('path');
const { createSeedData } = require('../data/seed');

const DATA_DIR = path.join(__dirname, '..', '..', 'data');
const DB_PATH = path.join(DATA_DIR, 'db.json');

let memoryDb = null;

function ensureDataDir() {
  if (!fs.existsSync(DATA_DIR)) {
    fs.mkdirSync(DATA_DIR, { recursive: true });
  }
}

function saveDb(db = memoryDb) {
  ensureDataDir();
  const tempPath = `${DB_PATH}.tmp`;
  fs.writeFileSync(tempPath, JSON.stringify(db, null, 2), 'utf8');
  fs.renameSync(tempPath, DB_PATH);
}

function initDb({ forceReset = false } = {}) {
  ensureDataDir();
  if (!forceReset && fs.existsSync(DB_PATH)) {
    const raw = fs.readFileSync(DB_PATH, 'utf8');
    memoryDb = JSON.parse(raw);
    return memoryDb;
  }

  memoryDb = createSeedData();
  saveDb(memoryDb);
  return memoryDb;
}

function getDb() {
  if (!memoryDb) {
    return initDb();
  }
  return memoryDb;
}

module.exports = {
  DB_PATH,
  initDb,
  getDb,
  saveDb,
};
