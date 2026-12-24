import {seedBooking} from './bookingFixtures.js'
import {seedLiving} from './livingFixtures.js'
import {seedDirectory} from './directoryFixtures.js'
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
  const server = spawn(process.execPath, ['server.js'], {
    windowsHide: true,
    stdio: 'inherit',
    env: {
      ...process.env, ...config, NODE_ENV: 'development', OTP_MODE: 'local',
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
