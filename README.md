# EventSphere

A production-grade Event Management Platform where organizations create and manage events, and users discover and register for them.

## Architecture Decisions

- **FastAPI**: Selected for its asynchronous capabilities, exceptional performance, and robust type-hinting support via Pydantic, ensuring strong API contracts.
- **MongoDB**: Used as the primary database due to its flexible document schema, making it ideal for storing dynamic event structures and scaling horizontally.
- **Redis**: Provides caching, rate limiting and best-effort realtime event publication. Durable ticket work is persisted in MongoDB and does not depend on Redis Pub/Sub delivery.
- **Flutter**: Chosen for its single-codebase cross-platform capabilities, enabling the creation of performant, natively compiled applications for iOS, Android, and Web from one codebase.
- **Docker**: Containerization ensures absolute consistency across development, testing, and production environments, eliminating "it works on my machine" issues.
- **JWT (JSON Web Tokens)**: Used for stateless, secure authentication. It allows horizontal scaling of the backend API without managing session state in a centralized database.
- **Persistent ticket worker**: Ticket jobs are stored in MongoDB before registration responses return. An in-process worker leases and retries those jobs; FastAPI `BackgroundTasks` is only an immediate fast path.

## Key Features

- **Luxury "Obsidian Editorial & Kinetic Glass" UI/UX**: Fully redesigned cross-platform Flutter app (`EventSphere`) with obsidian `#07080D` theme, Plus Jakarta Sans & Space Grotesk typography, shimmer skeletons, smooth route transitions, animated branding/splash across Web, Android, iOS, macOS, Windows, and Linux.
- **Smart Pass Wallet (`My Passes`)**: Next-Up featured boarding-pass hero card with live countdown, `Passes` / `Requests` / `History` tabs, search, live active-pass badge count, `.ics` calendar export, and 1-tap `Register Again`.
- **Public & Private Events**: Invite-only private events stay hidden from the attendee Discovery dashboard until approved by the organizer; re-entering the invite code shows real registration status (`Pending Approval`, `Registered + View QR Pass`, `Cancelled`). Organizers can close and **reopen** registrations anytime before the registration deadline passes.
- **Instant Signed QR Passes & Bulletproof Revocation**: v2 HMAC-SHA256 QR payloads include a random 96-bit `nonce` so cancelled/removed attendees' saved screenshots stay permanently invalid even after re-registration. Confirmed registrations issue tickets immediately via fast-path + durable MongoDB `ticket_jobs` worker.
- **Safe Re-Registration & Waitlists**: Cancelled spots (`admin` or `attendee`) release capacity, promote the next waitlisted guest atomically, invalidate old QR codes, and allow clean re-registration (public → confirmed/waitlisted; private → pending approval).
- **Live Real-Time Sync**: WebSocket updates (`REGISTRATION_UPDATE`, `EVENT_UPDATE`, `TICKET_READY`) automatically refresh attendee dashboards, Pass Wallet, ticket screens (instant live revocation), and organizer attendee lists.
- **Account & Security**: Argon2 password hashing, strict JWT verification, Redis rate limiting, organizer signup code protection, self-service **Delete Account** with password verification and full cascade cleanup, and a Login **Forgot password?** ("Coming Soon") placeholder.

## Tech Stack
| Layer | Technology |
|---|---|
| Mobile Frontend | Flutter |
| Backend API | FastAPI (Python) |
| Primary Database | MongoDB |
| Cache / Pub-Sub | Redis |
| Containerization | Docker + Docker Compose |
| Testing | Pytest |

## Prerequisites
- Docker and Docker Compose
- Flutter SDK (for mobile/web development)
- Python 3.11+ (for local backend development)

## Installation & Setup

1. **Clone the repository:**
   ```bash
   git clone <repository_url>
   cd eventsphere
   ```

2. **Configure the environment:**
   ```bash
   cp .env.example .env
   ```
   Set a strong `JWT_SECRET`, a private `ORGANIZER_SIGNUP_CODE` (minimum 12 characters), and `CHECKIN_GRACE_HOURS` (default `12`). Default `CORS_ORIGINS` allows `localhost`/`127.0.0.1` on ports `80`, `3000`, and `8085`.

3. **Start the application:**
   ```bash
   docker compose up --build -d
   ```

## Local Development
The `docker-compose.override.yml` is automatically used by Docker Compose to bind-mount the backend directory into the container. Code changes to the FastAPI backend will trigger an automatic reload via uvicorn.

- **API Base URL**: `http://localhost:8000/api/v1`
- **API Interactive Docs (Swagger)**: `http://localhost:8000/docs`
- **Health Check**: `http://localhost:8000/health`
- **Web Frontend (Docker Compose)**: `http://localhost:8085` (Nginx with SPA fallback for `go_router`)
- **Web Frontend (Flutter Dev Server)**: `cd frontend && flutter run -d chrome --web-port=3000`
- **Android Emulator Setup (Flutter 3.50.4 / Dart 3.14.4)**: Android SDK platforms `android-35` and `android-36`, `build-tools 36.0.0`, `NDK 28.2.13676358`, and `CMake 3.22.1`; project uses Gradle `9.5.0-bin`, AGP `9.3.1`, Kotlin `2.4.20`, and `kotlin.incremental=false` (fixes Windows cross-drive incremental Kotlin cache errors).

## Testing

### Backend
To run tests locally within the container (verified: **22/22 passing** on 2026-12-25):
```bash
docker compose exec fastapi pytest -v
```

### Frontend
Verified on 2026-12-25 (`flutter analyze --no-pub`: **0 errors, 0 warnings**, 50 info notices; `flutter test --no-pub`: **1/1 passing**):
```bash
cd frontend
flutter analyze
flutter test
```

## API Documentation
Full API specification and architectural documentation are available in the [`docs/`](./docs) directory.
Upgrade-specific references are in [`ARCHITECTURE.md`](./ARCHITECTURE.md),
[`REGISTRATION_AND_TICKETING.md`](./REGISTRATION_AND_TICKETING.md),
[`API_REFERENCE.md`](./API_REFERENCE.md), and
[`MANUAL_TESTING_GUIDE.md`](./MANUAL_TESTING_GUIDE.md).

## Project Structure
- `/backend`: FastAPI application source code, models, routers, and services.
- `/frontend`: Flutter application, providers, UI screens, and core networking.
- `/docs`: Markdown files for system architecture, database design, and feature requirements.
- `docker-compose.yml`: Production-ready service definitions.
- `docker-compose.override.yml`: Local development overrides (bind mounts).

## Screenshots
*(Insert screenshots of the User and Admin flows here)*
