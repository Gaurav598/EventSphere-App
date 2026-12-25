# EventSphere Frontend (Flutter)

Cross-platform Flutter client for **EventSphere** (Web, Android, iOS, macOS, Windows, Linux) styled with the **Obsidian Editorial & Kinetic Glass** design system.

## Highlights

- **Branding & Splash**: Custom orbital globe logo (`assets/images/app_logo.png`), obsidian aurora stage backdrop (`assets/images/auth_bg.png`), web favicon/PWA icons, animated web opening loader (`web/index.html`), and native dark Android launch screen.
- **Attendee Flows**: Discovery dashboard (public + approved private events), invite-code unlock, smart **Pass Wallet** (`My Passes`) with countdown hero card & tabs (`Passes`, `Requests`, `History`), perforated holographic QR passes with live revocation, favorites, `.ics` calendar export, and safe re-registration after cancellation.
- **Organizer Studio**: Create/edit/delete events, **Close / Reopen** registration (deadline-aware), private invite sharing, live WebSocket attendee tabs, CSV export, analytics dashboard, and QR scanner with live verification overlay.
- **Account & Security**: Profile editing, password-confirmed **Delete Account**, and Login `Forgot password?` ("Coming Soon") dialog.

## Running Locally

```bash
cd frontend
flutter pub get

# Web (dev server)
flutter run -d chrome --web-port=3000

# Android emulator
flutter run -d emulator-5554

# Analyze & Test
flutter analyze --no-pub
flutter test --no-pub
```

Docker Compose builds and serves the Flutter Web app via Nginx (SPA fallback for `go_router`) at `http://localhost:8085`.

> Note: Keep `package:flutter/material.dart` imports until `google_fonts` is upgraded past `8.x` (required for `material_ui` compatibility under Flutter 3.50+).
