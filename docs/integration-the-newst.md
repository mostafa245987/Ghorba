# Integration checkpoint based on the-newst

Base: dbddc186438e01d01a85edaa836215b6c1916d79. This working branch retains the teammate's UI, Aswan data, photos, password setup/login and optional Gmail adapter; the original feature/full-backend and the-newst branches are not rewritten.

Changes:
- Gmail OTP for an existing account requires the exact bound email at request and verification. Unbound accounts cannot be claimed through a new email. Local and Gmail challenge signatures are separated. Existing account OTP never binds a new email.
- Initial password setup is serialized, identical retries are safe, and changed-password retries are rejected. No password-reset endpoint added.
- Local demo never enables Gmail merely because SMTP credentials are inherited. Real email is opt-in only. Local terminal no longer prints recipient address.
- Offline-only Flutter navigation tests are explicitly skipped in API mode; they still run in default mode.
- Endpoint inventory: 80 explicit REST declarations; static media and the separate, unmounted MongoDB/Socket.IO tracking prototype are excluded.

Verification (Windows, disposable MySQL):
- Original teammate baseline: 58 backend checks passed; default Flutter 37 passed and 10 API-only skipped; analyzer clean. Full API-mode run exposed two offline-only tests being run against live-mode UI.
- Hardened: backend 60 passed, 0 failed. New regressions cover blocked legacy/mismatched/stale email OTP, valid bound email login, password exact retry and overwrite rejection, Aswan seed repeat + scoped directory metadata and referenced local media file existence.
- Flutter analysis: 0 issues. Default: 37 passed, 0 failed, 10 intentional skips. API mode: 45 passed, 0 failed, 2 intentional offline-only skips (47 unique widget/unit tests across both modes).
- Aswan source contains 100 places, 11 neighborhoods, 2 categories. All place rows inserted into isolated MySQL; rerun inserted 0. Directory response is scoped to Aswan, map URL returned. 48 local media references exist on disk (some refer to the same file).
- No live Gmail send, Android tap-through on this exact branch, image/venue accuracy or rights review, or standalone MongoDB tracking test was performed. Existing SQL migrations untouched. Email OTP is not proof of phone ownership; no production launch/credentials/real payments.

Next: verify actual Android registration/password login, Aswan cards/map/media and authenticated booking; decide whether the separate tracking prototype adds anything the canonical MySQL booking API lacks before integrating it. Keep real email opt-in and avoid sending private data.
