# Project architecture

[main.dart](../mobile/lib/main.dart) starts AppLayout. The Flutter code lives in mobile/lib/src. The app directory contains the screens and tab navigation, components contains shared widgets, and storage contains AppStorage and MockData. Styles and formatting live in styles and utils.

When GHORBA_API is set, onboarding loads active governorates and uses the existing OTP contract. SessionController restores and rotates credentials. SessionScope and a keyed Navigator discard the previous account's state. AccountPage uses AccountController, AccountRepository and the shared HTTP client. Only Android persists the refresh token in OS-backed secure storage. Web and other platforms require sign-in on restart. The restored Home, Explore, Map, Community and Account tabs load through API repositories in live mode. Living and booking workflows use their matching REST modules, with explicit loading and error states. Omit the define for the separate mock prototype.

See the [account API and verification notes](account-api.md). The additional root src prototype and standalone booking/community route drafts are not mounted by the canonical server.

The [Express server](../backend/server.js) binds to loopback. [Authentication middleware](../backend/auth.js) uses a shared MySQL pool and database-backed sessions. Register protected routes through the documented [route callback](../backend/README.md#reuse). Apply ownership checks within each feature.

The [database](../database/README.md) has 55 tables; V018 adds one review-target foreign key to the V017 baseline of 97. V019 seeds governorate reference data only. V002 contains location data structures and V003 defines authentication tables. The [ERD](../database/erd/Ghorba.drawio) covers the whole schema. The mounted modules are account, directory, living, community and booking in addition to /auth. See the [current route inventory](endpoints.md) and [requirements traceability](requirements-traceability.md). Payments and OTP delivery are local simulations; Flutter never accesses MySQL directly.
