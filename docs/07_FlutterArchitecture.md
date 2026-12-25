# 07 — Flutter Architecture

## Design System & Branding

- **Visual Theme**: **"Obsidian Editorial & Kinetic Glass"** (`lib/core/theme.dart` + `lib/shared/widgets/motion_primitives.dart`) — obsidian `#07080D`, electric violet `#7C6BFF`, aurora mint `#2DD4BF`, Plus Jakarta Sans & Space Grotesk typography, frosted glass surfaces, shimmer skeletons, tactile press scaling, staggered entrance choreography, and smooth `CustomTransitionPage` transitions.
- **Branding**: Official `EventSphere` name across Web, Android, iOS, macOS, Windows, and Linux with custom `assets/images/app_logo.png`, `assets/images/auth_bg.png`, web favicon/PWA icons, animated obsidian web loader (`web/index.html`), native dark Android splash & launcher mipmaps, and Windows `.ico`.

## Screens (13 Feature Screens)

| Screen | File | Purpose |
|---|---|---|
| Splash | `features/auth/ui/splash_screen.dart` | Rotating orbital emblem + auth session check (`WidgetsFlutterBinding.ensureInitialized()` called before `AuthProvider`) |
| Login | `features/auth/ui/login_screen.dart` | Email/password sign-in + `Forgot password?` ("Coming Soon") dialog |
| Signup | `features/auth/ui/signup_screen.dart` | Attendee / Organizer registration with segmented role switcher |
| Profile & Security | `features/auth/ui/profile_screen.dart` | Update name/password + password-confirmed **Delete Account** Danger Zone |
| Discovery Dashboard | `features/events/ui/event_list_screen.dart` | Public events + **approved private events**, search, category/date filters, favorites toggle, invite code unlock, live Pass Wallet count badge |
| Event Details | `features/events/ui/event_details_screen.dart` | Hero banner, live availability gauge, registration status banner (`Registered`, `Pending Approval`, `Waitlisted`, `Cancelled` + `Register Again`), inline invite code prompt, `.ics` export |
| Pass Wallet (`My Passes`) | `features/tickets/ui/my_tickets_screen.dart` | Next-Up countdown hero pass card, KPI strip, `Passes` / `Requests` / `History` tabs, search, 1-tap QR / Calendar / Cancel / `Register Again` |
| Digital Event Pass | `features/tickets/ui/ticket_details_screen.dart` | Perforated holographic QR card, auto-polling for pending passes, live revocation via WebSocket, offline cache warning |
| Organizer Studio | `features/admin/ui/admin_dashboard.dart` | Owned events CRUD, **Close / Reopen** toggle (deadline-aware), Invite code share modal, Analytics Bento grid |
| Create Event | `features/admin/ui/create_event_screen.dart` | Create public/private events with waitlist & schedule pickers |
| Edit Event | `features/admin/ui/edit_event_screen.dart` | Update event details, schedule, capacity, visibility & waitlist |
| Event Registrations | `features/admin/ui/event_registrations_screen.dart` | Live WebSocket attendee tabs (`Pending`, `Confirmed`, `Checked in`, `Waitlist`, `History`), approve/reject/cancel, CSV export |
| QR Scanner | `features/admin/ui/qr_scanner_screen.dart` | Animated viewfinder verifying signed QR payloads with green/red result overlay |

## Actual Project Structure

```
frontend/lib/
├── main.dart
├── core/
│   ├── api_client.dart
│   ├── constants.dart
│   ├── secure_storage.dart
│   ├── theme.dart
│   ├── theme_provider.dart
│   ├── validators.dart
│   ├── websocket_service.dart
│   └── models/paginated_response.dart
├── features/
│   ├── auth/{models,providers,services,ui}/
│   ├── events/{models,providers,services,ui}/
│   ├── tickets/{models,providers,services,ui}/
│   └── admin/{providers,services,ui}/
└── shared/widgets/
    ├── motion_primitives.dart
    ├── event_card.dart
    ├── loading_view.dart
    ├── error_view.dart
    ├── empty_state_view.dart
    ├── animated_toast.dart
    ├── animated_dialog.dart
    └── animated_confirm_dialog.dart
```

## Realtime & State Sync

- `EventProvider`, `TicketProvider`, `AdminProvider`, and `EventRegistrationsScreen` subscribe to `WebSocketService().stream` for `REGISTRATION_UPDATE`, `EVENT_UPDATE`, and `TICKET_READY`.
- Logout and account deletion clear tokens, offline cached tickets, `TicketProvider`, and `EventProvider` private invite codes.
- `ApiClient` intercepts `401` responses to wipe stale auth sessions and redirect back to `/login`.
