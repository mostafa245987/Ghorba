import { createPool } from './auth.js'
import { seedAswan } from './aswanSeed.js'

const pool = createPool(process.env)
try {
  const [schema] = await pool.query(
    'SELECT 1 FROM schema_migrations WHERE version_no=19 AND applied_at IS NOT NULL',
  )
  if (!schema.length) throw new Error('Apply V019 before importing Aswan data')
  const summary = await seedAswan(pool)
  console.log('Aswan import complete:', summary)
} finally {
  await pool.end()
}
