# EventSphere — Live Experiences, Elevated

A production-grade **Live Experiences & Digital Ticketing Platform** where organizers curate public or invite-only experiences and attendees discover events, reserve seats, and carry cryptographically signed QR passes.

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

## Installation & Setup (Windows / macOS / Linux)

### Option A: One-Command Docker Quickstart (Recommended — No Flutter/Python needed)

Works identically on **Windows, macOS (Intel & Apple Silicon), and Linux**:

1. **Clone the repository:**
   ```bash
   git clone https://github.com/Gaurav598/EventSphere-App.git
   cd EventSphere-App
   ```

2. **Create `.env` from `.env.example`:**
   - **macOS / Linux:**
     ```bash
     cp .env.example .env
     ```
   - **Windows (PowerShell):**
     ```powershell
     Copy-Item .env.example .env
     ```
   *(Optional)* Edit `.env` to set your own `JWT_SECRET`, `ORGANIZER_SIGNUP_CODE` (minimum 12 characters), and `CHECKIN_GRACE_HOURS` (default `12`). Default `CORS_ORIGINS` allows `localhost`/`127.0.0.1` on ports `80`, `3000`, and `8085`.

3. **Start all services (MongoDB, Redis, FastAPI, Web Frontend):**
   ```bash
   docker compose up --build -d
   ```

4. **Open the app:**
   - **Web App**: `http://localhost:8085`
   - **API Swagger Docs**: `http://localhost:8000/docs`
   - **Health Check**: `http://localhost:8000/health`

### Option B: Run Flutter Locally (Android / iOS / Web / Desktop)

Keep the backend running via `docker compose up -d mongodb redis fastapi`, then:

1. **Prerequisites**: Flutter `3.50+` (Dart `3.12+`) and Android Studio (for Android) or Xcode + CocoaPods (for iOS/macOS).
   - **Windows only**: Enable Developer Mode once (`start ms-settings:developers`) so Flutter plugin symlinks work.
2. **Install & run from `frontend/`** (note: always run Flutter commands inside `frontend/`, not repo root):
   ```bash
   cd frontend
   flutter pub get
   flutter run -d chrome --web-port=3000   # Web dev server
   flutter run                             # Connected Android/iOS emulator or device
   ```
3. **Physical phone / custom backend URL**:
   ```bash
   flutter run --dart-define=API_BASE_URL=http://<YOUR_LAN_IP>:8000/api/v1
   ```
   *(Android Emulator automatically uses `http://10.0.2.2:8000/api/v1`; iOS Simulator & Web automatically use `http://127.0.0.1:8000/api/v1`.)*
4. **Android Gradle notes**: Configured with Gradle `9.5.0-bin`, AGP `9.3.1`, Kotlin `2.4.20`, `kotlin.incremental=false` (avoids Windows cross-drive cache locks), and automatic SDK/NDK/CMake download enabled so fresh machines don't need manual SDK hunting.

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
- `docker-compose.yml`: Full-stack service definitions (MongoDB, Redis, FastAPI, Nginx Flutter Web).

## Screenshots
*(Insert screenshots of the User and Admin flows here)*
