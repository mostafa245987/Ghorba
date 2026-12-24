import express from 'express'
import {fileURLToPath} from 'node:url'
import {apiLimit} from './auth.js'
import {registerAccount} from './account.js'
import {registerDirectory} from './directory.js'
import {registerLiving} from './living.js'
import {registerBooking} from './booking.js'
import {registerCommunity} from './community.js'
import {createBookingsRouter} from './bookings.routes.js'
import {createCommunityRouter} from './community.routes.js'

export function registerRoutes(app,pool,secret){
  const photos=fileURLToPath(new URL('./data/aswan_photos/',import.meta.url))
  app.use('/media/aswan',express.static(photos,{maxAge:'1d',fallthrough:false}))
  registerAccount(app,pool)
  registerDirectory(app,pool)
  registerLiving(app,pool)
  const communityLimit=apiLimit(),bookingLimit=apiLimit()
  registerCommunity(app,pool,communityLimit)
  registerBooking(app,pool,secret,bookingLimit)
  app.use('/community',createCommunityRouter(pool,communityLimit))
  app.use('/bookings',createBookingsRouter(pool,bookingLimit))
}
