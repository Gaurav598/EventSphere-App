# 03 — Feature Requirements

## 3.1 User-Facing Features

### Authentication
- Register with name, email, password (organizer signup requires matching `ORGANIZER_SIGNUP_CODE`)
- Login with email + password → returns JWT (rate-limited; includes `Forgot password?` Coming Soon dialog)
- Profile & Security: update name/password or permanently **Delete Account** (password-confirmed cascade cleanup)
- Passwords stored as Argon2 hashes (never plaintext)

### Browse Events
- List all upcoming events (paginated)
- Each event card shows: name, category, date, location, seats remaining
- List is served from Redis cache when available (see 06_RedisUsage.md)

### Search Events
- Search by name, category, or location
- Optional filters: date range, "available seats only"

### Event Details
- Full event description
- Category-specific fields (see 04_DatabaseDesign.md — flexible schema)
- Live "seats remaining" count
- Register button (disabled if event is full or registration closed)

### Register for Event
- One registration per user per event (enforce via unique index)
- Public events reserve capacity atomically, confirm immediately (or waitlist if enabled & full), and generate a **READY** v2 signed QR ticket on the fast path
- Private events require a valid trimmed/case-insensitive invite code and enter `pending` approval (**no ticket & hidden from Discovery dashboard until approved**)
- Cancelled registrations can safely **re-register** (public → confirmed/waitlisted; private → pending approval with a brand-new QR nonce on re-approval)
- Rate-limited to prevent abuse/spam registrations

### QR Code Ticket & Pass Wallet
- Each confirmed registration generates a unique v2 HMAC-SHA256 signed QR payload containing a random 96-bit `nonce`
- Revoked/cancelled tickets stay permanently invalid even if screenshotted or re-registered within the same second
- **Pass Wallet (`My Passes`)**: Next-Up countdown hero pass card, `Passes` / `Requests` / `History` tabs, search bar, live active badge count, `.ics` calendar export, and 1-tap `Register Again`
- Real-time WebSocket sync auto-updates Discovery, Pass Wallet, live ticket views (instant revocation), and Organizer attendee lists

### View Registration History
- List of all events the user has registered for
- Status: upcoming / attended / cancelled (if cancellation is supported)

## 3.2 Admin-Facing Features

### Create Event
- Admin-only endpoint
- Accepts category-specific fields (flexible payload)
- Sets capacity, registration deadline, category, location, date

### Update Event
- Edit any event field before it starts
- Cannot reduce capacity below current registration count

### Delete Event
- Soft-delete recommended (mark `isDeleted: true`) instead of hard delete, to preserve registration history/analytics

### Close / Reopen Registration
- Manually close registration before capacity is reached
- **Reopen** a closed event anytime while `registrationDeadline >= now` and `eventDate > now` (rejected server-side once deadline passes)

### View Registrations (per event)
- List of all users registered for a specific event
- Exportable (CSV) for offline use

### Event Analytics (Admin Dashboard)
- Top registered events
- Total registrations (platform-wide, and per event)
- Category-wise registration breakdown
- Monthly registration trends
- Upcoming events count

## 3.3 Explicit Non-Goals (v1)

To keep scope realistic for a solo/small-team build:
- No payment integration
- No seat-map / seat-number selection
- No push notifications infrastructure (Pub/Sub demo is enough; real push notification delivery is out of scope for v1)
- No multi-admin roles/permissions hierarchy (single "admin" role is enough)
- No social login (email/password only, unless you want to extend later)

## 3.4 Feature-to-Skill Mapping

| Feature | Primary Skill Demonstrated |
|---|---|
| Register/Login | JWT, Pydantic validation, password hashing |
| Browse/Search Events | MongoDB querying + indexing, Redis caching |
| Register for Event | Transactions/atomic capacity checks, background tasks |
| QR Ticket | Background tasks, file/byte generation, async I/O |
| Admin Analytics | MongoDB aggregation pipelines |
| Rate Limiting | Redis (fixed-window or sliding-window counters) |
| New Registration Notification | Redis Pub/Sub |
