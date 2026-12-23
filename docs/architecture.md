# Project architecture

[main.dart](../mobile/lib/main.dart) starts AppLayout. The Flutter code lives in mobile/lib/src. The app directory contains the screens and tab navigation, components contains shared widgets, and storage contains AppStorage and MockData. Styles and formatting live in styles and utils.

Onboarding and OTP verification select the API flow when GHORBA_API is set. [AuthApi](../mobile/lib/src/app/auth_api.dart) sends HTTP requests and holds the verified session in memory. Other screens keep their existing mock interactions. The Flutter client does not persist sessions or refresh them automatically.

The [Express server](../backend/server.js) binds to loopback. [Authentication middleware](../backend/auth.js) uses a shared MySQL pool and database-backed sessions. Register protected routes through the documented [route callback](../backend/README.md#reuse). Apply ownership checks within each feature.

The [database](../database/README.md) has 55 tables and 97 foreign keys. V002 contains location data structures and V003 defines authentication tables. The [ERD](../database/Ghorba.drawio) covers the whole schema. Schema coverage does not imply that every module has a running API.
