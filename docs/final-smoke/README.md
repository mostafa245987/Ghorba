# Final branded Android smoke test - 24 December 2026

## Scope and outcome

Actual Android emulator, APK built from a38215a (all later commits up to this evidence are documentation/database folder layout only). Fresh isolated local Express/MySQL demo. A fictional test resident, local OTP only, no actual SMS or payment. API returned 27 unique governorate IDs.

| Check | Result | Evidence |
|---|---|---|
| Branded app opened | Pass | [Splash](01-branded-splash.png) |
| Session from prior disposable DB rejected on relaunch | Pass | Registration reopened |
| Original registration layout with supplied logo | Pass | [Registration](02-branded-registration.png) |
| Actual API-loaded governorate selection | Pass | [Picker](03-governorate-selector.png) |
| Fictional resident registration via local OTP, selected Aswan | Pass | [Home](04-fresh-aswan-home.png) |
| Non-Cairo empty directory; no Cairo fixture leakage | Pass | [Explore](05-aswan-directory-empty.png) |
| Exact-build restart persistence | Not verified | Emulator exited during relaunch; one normal restart did not become visible to ADB in the check window |

The earlier Android Phase 1-5 workflows separately verified persistence for account/session, favorites/checklist, living, moderation and booking/financial records. The new branded build was not freshly tapped through every one of those flows. The full automated source gate passed 57 backend tests and 46 unique Flutter tests; zero analysis issues. No production deployment, real payments or SMS were attempted.

## Screenshot-to-requirement guide

This fresh capture set supports FR-01 (onboarding/OTP), FR-09 (Home locality), FR-04/FR-11/FR-12 (directory empty state), and observed FR-16 navigation. It does not prove all actions or roles. The separately delivered Ghorba_Implementation_and_Test_Report.pdf has the complete endpoint inventory, test results, limitations and 14 earlier real synthetic Android screenshots, explicitly labeled by checkpoint: map/provider discovery, publishing housing, roommate matching, budget, community/report moderation, tracking, invoice, refund and warranty. Use those as historical behavior evidence; do not label archived screenshots as fresh tests.

OTP values, test phone numbers, logs, and private runtime data are intentionally excluded from these screenshot files.
