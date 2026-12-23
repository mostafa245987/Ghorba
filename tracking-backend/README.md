# Moghtareb Tracking Backend & Flutter Integration

This folder contains the complete, live-tested Node.js + Express + MongoDB + Socket.IO backend for the Tracking Screen (#9284) and the drop-in Flutter integration files.

- ackend/ — Express + Mongoose + Socket.IO server, seed script, Postman collection (30 requests), and E2E test suite (
pm run test:e2e).
- lutter_integration/ — Drop-in Dart models, dio API client, socket_io_client service, integrated 	racking_screen.dart, and INTEGRATION_GUIDE.md.
- ackups/ — Backup of the original standalone 	racking_screen.dart.

> Local .env, 
ode_modules/, and portable MongoDB runtime (.runtime/) are excluded for security and repository size. Copy ackend/.env.example to ackend/.env before running.
