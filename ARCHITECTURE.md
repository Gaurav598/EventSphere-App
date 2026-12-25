# EventSphere Architecture

## Runtime components

- **Flutter Frontend (`EventSphere`)**: Feature-scoped services and `ChangeNotifier` providers (`AuthProvider`, `EventProvider`, `TicketProvider`, `AdminProvider`, `ThemeProvider`). Tokens and downloaded offline tickets are stored in `flutter_secure_storage`. Visual layer uses the **"Obsidian Editorial & Kinetic Glass"** design system (`motion_primitives.dart`, `theme.dart`, Plus Jakarta Sans + Space Grotesk) with official cross-platform branding (`app_logo.png`, `auth_bg.png`, favicon, native splash screens). `main()` calls `WidgetsFlutterBinding.ensureInitialized()` prior to initializing `AuthProvider` / `SecureStorage`.
- **FastAPI Backend**: Routers validate transport input and delegate lifecycle rules to services.
- **MongoDB**: Authoritative store for users, events, registrations, favorites, tickets, and durable `ticket_jobs`.
- **Redis**: Optional event-list caching (invalidated on event/registration/account mutations), rate limiting, and best-effort Pub/Sub (dedicated subscriber connection with `socket_timeout=None`). Registration and ticket correctness do not depend on Redis Pub/Sub delivery.
- **WebSockets (`/ws`)**: Broadcasts `REGISTRATION_UPDATE`, `EVENT_UPDATE`, and `TICKET_READY` so attendee dashboards, Pass Wallet, live ticket views, and organizer attendee lists refresh automatically without manual reload.
- **Docker Compose**: Serves the Flutter Web build through Nginx on port `8085` with `try_files` SPA fallback for `go_router`, FastAPI on `8000`, MongoDB 7, and Redis 7. Default `CORS_ORIGINS` allows ports `80`, `3000`, and `8085`.
- **`AdminService._aggregate()`**: Supports both awaitable PyMongo `AsyncMongoClient` cursors and synchronous `mongomock_motor` cursors.
- **Ticket Worker**: A lightweight in-process worker starts with FastAPI and continuously reclaims expired leases. Fast-path generation runs immediately on confirmation/approval so attendees receive `READY` tickets without polling lag.

## Data ownership & visibility

`events.createdBy` is the organizer boundary. Every organizer mutation, registration list/export, check-in, and analytics query resolves events through that boundary.

Public event discovery excludes private and deleted events. Private events are resolved by a case-insensitive, trimmed invite code, and verified again at registration time. Organizer invite secrets are never returned by public or attendee DTOs.

On the attendee Discovery dashboard (`EventListScreen`), approved private registrations (`confirmed` / `checked_in`, non-deleted) are merged into the visible list. Pending, waitlisted, rejected, and cancelled private events stay hidden from Discovery and live exclusively inside the **Pass Wallet** (`MyTicketsScreen`).

## Durable ticket flow & re-registration safety

```text
confirmed registration (public register or organizer approve)
        |
        v
upsert/reset ticket_jobs(registrationId, pending)  -- resets cancelled/failed/completed-without-valid-ticket
        |
        v
fast-path process_ticket_job()  -- atomic lease: pending/retryable -> processing
        |
        +---- success ----> issue unique v2 signed ticket (random 96-bit nonce, bumped ticketVersion)
        |                   -> registration.ticketStatus=READY + broadcast TICKET_READY
        |
        +---- failure ----> retryable + backoff -> FAILED after max attempts
                              |
                              +-> worker retries automatically or attendee manually requeues
```

When a registration is cancelled (by organizer or attendee), all issued tickets are marked `isValid: false`, open jobs are marked `cancelled`, capacity is released, and the next waitlisted attendee is promoted. If the user later re-registers, the cancelled record is atomically reclaimed (keeping the unique `(userId, eventId)` index intact) and goes through the full lifecycle again (private → `pending`; public → `processing` → `confirmed`/`waitlisted`) with a **brand-new v2 QR payload & nonce**.

## QR trust boundary

QR data is an HMAC-SHA256 signed canonical payload containing `eventId`, `issuedAt`, `nonce` (v2, 96-bit random hex), `registrationId`, `type`, `userId`, and `version` (`v1` legacy payloads remain verifiable if already issued). Check-in verifies:
1. Cryptographic HMAC signature and strict claim schema
2. Exact matching `qrPayload` in MongoDB with `isValid: true`
3. Registration belongs to the event, matches `userId`, and has `status == "confirmed"`
4. Event belongs to the scanning organizer and check-in grace window has not expired
5. Conditional atomic transition `confirmed -> checked_in`

Because every issued ticket carries a fresh random `nonce`, even a screenshot captured before cancellation/re-registration is **permanently rejected** with `409 INVALID_TICKET`. Offline cached display in Flutter is wiped immediately upon server rejection or cancellation and never bypasses online check-in.

## Startup reconciliation

Before accepting traffic, the backend creates required indexes (including partial unique index `events_invite_unique_v2`), recovers interrupted `processing` registrations, backfills missing durable ticket jobs, and rebuilds each event's `confirmedRegistrationIds` and `registeredCount`.

## Operational boundaries

- Redis failure degrades caching, rate limiting, and Pub/Sub hints; MongoDB-backed lifecycle work remains available.
- MongoDB availability is required for API readiness.
- Email-based password reset (UI placeholder present on Login screen), push notifications, and payments are planned future enhancements.
