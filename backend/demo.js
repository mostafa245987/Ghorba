import {seedBooking} from './bookingFixtures.js'
import {seedLiving} from './livingFixtures.js'
import {seedDirectory} from './directoryFixtures.js'
import {seedAswan} from './aswanSeed.js'
import { randomBytes } from 'node:crypto'
import { once } from 'node:events'
import { spawn } from 'node:child_process'
import { withDatabase } from './testDatabase.js'

// A private development demo. Never read an existing application's DB settings.
await withDatabase(async (pool, config) => {
  await pool.query(`INSERT INTO neighborhoods(governorate_id,name_ar,center)
    VALUES (1,'المعادي',ST_GeomFromText('POINT(30 31)',4326))`)
  await seedDirectory(pool)
  await seedLiving(pool)
  await seedBooking(pool)
  const aswanSummary = await seedAswan(pool)
  console.log('Seeded Aswan directory:', aswanSummary)
  // Only the disposable sample uses synthetic offsets around the V019 Cairo anchor.
  // Keep nearby markers in the initial 5 km viewport without changing real data.
  await pool.query(`UPDATE service_providers p JOIN governorates g USING(governorate_id)
    SET p.location=g.center WHERE g.name_ar='القاهرة'`)
  await pool.query(`UPDATE places p JOIN governorates g USING(governorate_id)
    SET p.location=ST_GeomFromText(CONCAT('POINT(',ST_Longitude(g.center)+0.001,' ',
      ST_Latitude(g.center)+0.002,')'),4326,'axis-order=long-lat')
    WHERE g.name_ar='القاهرة' AND ROUND(ST_Latitude(p.location),5)=30.002`)
  // Never send real email merely because inherited SMTP secrets exist. Opt in explicitly.
  const otpMode = process.env.OTP_MODE === 'gmail' ? 'gmail' : 'local'
  console.log(`OTP delivery mode: ${otpMode}`)
  const server = spawn(process.execPath, ['server.js'], {
    windowsHide: true,
    stdio: 'inherit',
    env: {
      ...process.env, ...config, NODE_ENV: 'development', OTP_MODE: otpMode,
      OTP_KEY: randomBytes(32).toString('hex'), PORT: '31985',
      WEB_ORIGIN: 'http://localhost:7357'
    }
  })
  const stop = () => server.kill()
  process.once('SIGINT', stop)
  process.once('SIGTERM', stop)
  const [code] = await once(server, 'exit')
  process.off('SIGINT',stop)
  process.off('SIGTERM',stop)
  if (code) process.exitCode = code
})
