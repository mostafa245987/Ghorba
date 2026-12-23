require('dotenv').config();
const { initDb } = require('./config/db');
const { createApp } = require('./app');

const PORT = Number(process.env.PORT) || 3000;

initDb();
const app = createApp();

app.listen(PORT, () => {
  console.log(`🚀 Moghtareb API running at http://localhost:${PORT}`);
  console.log(`📘 HomeScreen API:        http://localhost:${PORT}/api/home`);
  console.log(`📗 Governorate Guide API: http://localhost:${PORT}/api/governorates/current/guide`);
});
