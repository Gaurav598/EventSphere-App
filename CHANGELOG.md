# Changelog

## UI/UX Redesign, Branding, Pass Wallet & Lifecycle Fixes — 2026-12-25 (`bd8d335`)

### Added
- **Obsidian Editorial & Kinetic Glass UI/UX Redesign** (`frontend/lib/shared/widgets/motion_primitives.dart`, `theme.dart`, `main.dart`, all 13 screens & 7 shared widgets): obsidian `#07080D` dark aesthetic, violet/mint aurora mesh backgrounds, glass cards, shimmer loading skeletons, perforated holographic boarding-pass QR tickets, tactile press scaling, staggered entrance choreography, and smooth page transitions.
- **Complete EventSphere Branding**: custom 2x-supersampled orbital globe emblem (`assets/images/app_logo.png`), luxury aurora stage artwork (`assets/images/auth_bg.png`), web favicon & PWA icons, animated obsidian web splash loader (`web/index.html`, `web/manifest.json`), native dark Android splash & launcher mipmaps, Windows `.ico`, and consistent `EventSphere` app name across Web, Android, iOS, macOS, Windows, and Linux.
- **Smart Pass Wallet (`My Passes`)** (`my_tickets_screen.dart`, `event_list_screen.dart`): Next-Up hero pass card with countdown, `Passes` / `Requests` / `History` tabs, search bar (3+ items), KPI strip, `.ics` calendar action, 1-tap `Register Again` on cancelled items, and live active-pass badge count on the Discovery top bar.
- **Reopen Closed Event** (`PATCH /api/v1/admin/events/{id}/reopen-registration`): organizers can reopen closed events until `registrationDeadline` passes (`400 REGISTRATION_DEADLINE_PASSED` / `EVENT_STARTED` enforced server-side).
- **Self-Service Delete Account** (`DELETE /api/v1/auth/me`, `profile_screen.dart`): password-confirmed deletion with full cleanup of active registrations, capacity release, waitlist promotion, ticket invalidation, favorites, and soft-deletion of owned organizer events.
- **Forgot Password Placeholder** (`login_screen.dart`): clean `Reset Password — Coming Soon` dialog.
- **v2 Cryptographic QR Nonces** (`backend/app/core/security.py`, `ticket_generator.py`): fresh 96-bit random `nonce` per issued ticket and incremented `ticketVersion` so revoked screenshots remain permanently invalid even after same-second re-registration (legacy v1 verification preserved).
- **Live Scanner Result Overlay** (`qr_scanner_screen.dart`): unmistakable green `VALID PASS` / red `INVALID / REVOKED PASS` overlay.

### Fixed
- **Instant ticket generation**: fast-path `process_ticket_job` on both public registration and admin approval so responses return `ticketStatus: "READY"` immediately without polling lag.
- **Ticket job reset bug** (`ticket_queue.py`): `enqueue_ticket` now resets `cancelled`, `failed`, `retryable`, and `completed`-without-valid-ticket jobs back to `pending`, and `process_ticket_job` checks `isValid: True`.
- **Safe re-registration after cancellation** (`registration_service.py`): cancelled registrations atomically transition back to `pending` (private) or `processing` (public) instead of throwing `409 ALREADY_REGISTERED`. Rejected requests remain blocked (`409 REGISTRATION_REJECTED`).
- **Private approval dashboard visibility & invite re-entry** (`event_list_screen.dart`, `event_details_screen.dart`): approved private events merge onto the attendee's Discovery dashboard automatically while pending/cancelled/rejected stay hidden; re-entering the invite code shows real registration status and includes an inline code prompt if missing.
- **Real-time WebSocket sync** (`ticket_provider.dart`, `event_registrations_screen.dart`, `admin_service.py`, `ticket_queue.py`): live updates for `REGISTRATION_UPDATE`, `EVENT_UPDATE`, and `TICKET_READY`, plus instant live QR revocation and offline cache wiping when rejected by the server.
- **Flutter Android startup binding bug** (`main.dart`, `auth_provider.dart`): added `WidgetsFlutterBinding.ensureInitialized()` and `try/finally` hardening so `SecureStorage` never hangs Android startup on the splash screen.
- **Cache invalidation, invite normalization & account switching** (`admin_service.py`, `event_service.py`, `my_tickets_screen.dart`): added missing `invalidate_event_cache()` calls, trimmed/uppercased invite codes, hid empty `PopupMenuButton` on history items, and cleared `TicketProvider` / private invite codes on logout.

### Verification status
- Backend `docker exec eventsphere-app-fastapi-1 pytest -v`: **22/22 passed** (2 deprecation/config warnings).
- Live `GET http://localhost:8000/health`: `{"status":"ok","version":"1.0.0","checks":{"mongodb":"ok","redis":"ok"}}`.
- Frontend `flutter analyze --no-pub`: **0 errors, 0 warnings** (`50 info` notices).
- Frontend `flutter test --no-pub`: **1/1 passed** (`App smoke test`).
- Web Docker container (`http://localhost:8085/`): rebuilt & verified HTTP `200`.
- Android APK (`emulator-5554`): rebuilt, installed & verified live with zero startup errors.

## Verification, fixes & Docker/stack audit — 2026-12-25

### Fixed
- **Backend crash when `eventEndDate` is omitted** (`backend/app/models/event.py`): `_ensure_timezone` now returns `None` instead of raising `AttributeError`.
- **Partial unique index in test mock** (`backend/app/db/mongo.py`): created `events_invite_unique_v2` via `create_index(...)` directly so `mongomock_motor 0.0.28` preserves `partialFilterExpression` alongside real MongoDB 7.
- **Redis Pub/Sub subscriber timeout** (`backend/app/background/registration_subscriber.py`): switched to a dedicated subscriber connection with `socket_timeout=None` so idle `pubsub.listen()` no longer dies after 2s.
- **Ticket worker resilience** (`backend/app/background/ticket_queue.py`): wrapped loop iterations in `try/except` with logging so transient DB errors cannot stop the worker permanently.
- **Docker web frontend & CORS** (`backend/app/core/config.py`, `frontend/.dockerignore`, `frontend/nginx.conf`, `frontend/Dockerfile`): added `http://localhost:8085` / `http://127.0.0.1:8085` to default `CORS_ORIGINS`, excluded heavy build artifacts from Docker context, and configured Nginx `try_files` SPA fallback for `go_router`.
- **Security dependency bumps** (`backend/requirements.txt`): upgraded `PyJWT` `2.8.0 -> 2.15.1` and `python-multipart` `0.0.9 -> 0.0.37`.
- **Curated branch hardening** (`admin_service.py`, `security.py`, `ticket_queue.py`, `events.py`, `test_auth_flow.py`, `qr_scanner_screen.dart`, `event_list_screen.dart`, `create_event_screen.dart`, `edit_event_screen.dart`): added PyMongo Async / `mongomock_motor` `_aggregate()` helper, moved ownership check before status short-circuit, auto-generated/cleared `inviteCode` on public↔private toggle, used `matched_count` in ticket job completion, rejected `bool` for `issuedAt`, escaped `\r` in iCal, updated organizer-signup tests, unwrapped `DioException.error` in scanner, fixed `"onward"` date filter (`_dateTo = null`), and clamped `showDatePicker` `initialDate`.
- **WebSocket & test fixes** (`frontend/lib/core/websocket_service.dart`, `frontend/test/widget_test.dart`): stopped infinite reconnect after `disconnect()`, removed unused import, and added missing `ThemeProvider` in smoke test.
- **Android toolchain alignment** (`frontend/android/` & `frontend/pubspec.lock`): Gradle `9.5.0-bin`, AGP `9.3.1`, Kotlin `2.4.20`, `kotlin.incremental=false`, lighter `-Xmx4G` heap, `android:label="EventSphere"`, Windows cross-drive `build.gradle.kts` guard, and `BlendMode.srcOver` scrims.

### Verification status
- Backend `docker compose exec -T fastapi pytest -v`: **17/17 passed** (2 deprecation/config warnings).
- Live `GET http://localhost:8000/health`: `{"status":"ok","version":"1.0.0","checks":{"mongodb":"ok","redis":"ok"}}`.
- Frontend `flutter analyze --no-pub`: **0 compile errors** (99 info/warning items, mostly Flutter 3.47+ `material_ui` and `withOpacity` deprecation notices).
- Frontend `flutter test --no-pub`: **1/1 passed** (`App smoke test`).
- Android `flutter build apk --debug` (verified with NDK `28.2.13676358`, CMake `3.22.1`, `android-35`, `android-36`).

## Platform upgrade — 2026-09-26

### Backend

- Replaced split increment/insert behavior with tokenized, idempotent seat reservations and recoverable registration states.
- Added safe cancellation, waitlist ordering/promotion, legacy counter reconciliation and idempotent event cancellation compensation.
- Added persistent MongoDB ticket jobs, atomic leases, retry/backoff, continuous expired-lease recovery and idempotent QR generation.
- Strengthened signed QR claims and organizer-scoped, concurrent-safe check-in.
- Scoped event CRUD, registrations, exports and all analytics to the owning organizer.
- Added attendee cancellation, favorites, calendar export and ticket retry APIs.
- Added event end time, waitlist configuration, ticket/check-in analytics fields and richer CSV export.
- Protected organizer signup with an environment-provided invitation code and removed committed demo credentials from documentation.
- Required the private-event invite code again at registration time instead of trusting knowledge of an event identifier.
- Added compound indexes for ownership, waitlists, jobs and favorites; pinned a Redis client compatible with the test fake.

### Flutter

- Separated registration lifecycle data from issued ticket data.
- Added pending, waitlisted, confirmed, ticket-processing, retryable/failed, rejected, cancelled and checked-in presentations.
- Added attendee cancellation, explicit ticket retry and secure offline ticket caching with logout cleanup and authoritative-check-in warnings.
- Updated scanner integration to submit the full signed QR payload; removed raw registration-ID check-in.
- Added persistent favorites, favorites view, card/detail bookmark controls, date filtering and contract-correct pagination.
- Added calendar export, event start/end time editing and waitlist configuration.
- Expanded organizer registration management to pending, confirmed, checked-in, waitlisted and history views with ticket status.
- Expanded organizer analytics with checked-in, waitlisted and cancelled counts sourced from the backend.
- Added organizer invitation-code input and safer deep-link handling for ticket details.
- Wired API `401` responses to clear in-memory authentication and route expired sessions back to login.

### Verification status

- Before the final implementation-only pass, the backend suite reported 10/10 passing and the added reliability/security module reported 6/6 passing.
- `flutter analyze` was run before the final pass: it reported no compile errors, but existing deprecation/info warnings remained.
- Per user instruction, Docker builds, emulator/device runs and final suites were not run after the last implementation changes. Follow `MANUAL_TESTING_GUIDE.md`.
