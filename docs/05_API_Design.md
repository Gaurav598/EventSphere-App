# 05 — API Design

> For the latest concise contract reference including response examples and WebSocket payloads, see [`API_REFERENCE.md`](../API_REFERENCE.md).

## Conventions

- Base path: `/api/v1`
- Auth: `Authorization: Bearer <JWT>` header on protected routes
- Success envelope: `{ "success": true, "data": {}, "message": "string" }`
- Error envelope: `{ "success": false, "error": { "code": "string", "message": "string" } }`

## Auth Endpoints

| Method | Path | Auth | Description |
|---|---|---|---|
| POST | `/auth/register` | none | Create attendee or invited organizer (`organizerCode` required for `admin`) |
| POST | `/auth/login` | none | Authenticate, returns JWT. **Rate-limited.** |
| GET | `/auth/me` | user | Get current logged-in user's profile |
| PUT | `/auth/me` | user | Update name or password |
| DELETE | `/auth/me` | user | Delete account (requires current `password`) with full cascade cleanup |

## Event Endpoints (Public / User)

| Method | Path | Auth | Description |
|---|---|---|---|
| GET | `/events` | none | List public events (paginated, filterable). **Redis-cached.** |
| GET | `/events/{event_id}` | none | Get single event details (`inviteCode` stripped) |
| GET | `/events/invite/{code}` | none | Resolve private invite code (case-insensitive, trimmed) |
| GET | `/events/search?q=` | none | Search public events by name/category/location |
| GET | `/events/{event_id}/calendar` | none | Export event as `.ics` calendar file |

## Registration & Favorites Endpoints (User)

| Method | Path | Auth | Description |
|---|---|---|---|
| POST | `/events/{event_id}/register` | user | Register or safely re-register after `cancelled` (public → instant `READY` ticket or waitlisted; private → `pending`). **Rate-limited.** |
| GET | `/registrations/me` | user | List current user's registrations with event data & ticket status |
| DELETE | `/registrations/{registration_id}` | user | Cancel registration, invalidate tickets, release seat & promote waitlist |
| GET | `/registrations/{registration_id}/ticket` | user | Get valid (`isValid: true`) v2 signed QR ticket |
| POST | `/registrations/{registration_id}/ticket/retry` | user | Requeue failed/retryable ticket job |
| GET | `/favorites` | user | List accessible favorite events |
| POST / DELETE | `/events/{event_id}/favorite` | user | Add / remove event favorite |

## Organizer Studio — Experience & Guest Operations (Owner-Scoped)

| Method | Path | Auth | Description |
|---|---|---|---|
| GET | `/admin/events` | admin | List owned events (paginated) |
| POST | `/admin/events` | admin | Create a new event (max 3 active per organizer) |
| PUT | `/admin/events/{event_id}` | admin | Update an owned event |
| DELETE | `/admin/events/{event_id}` | admin | Soft-delete an owned event & invalidate tickets |
| PATCH | `/admin/events/{event_id}/close-registration` | admin | Close registration manually |
| PATCH | `/admin/events/{event_id}/reopen-registration` | admin | Reopen closed event while deadline has not passed |
| GET | `/admin/events/{event_id}/registrations` | admin | List all registrations for an owned event |
| GET | `/admin/events/{event_id}/registrations/export` | admin | Export registrations as CSV |
| PUT | `/admin/registrations/{registration_id}/status` | admin | `confirmed`, `rejected`, or `cancelled` (instant ticket generation on approve; full invalidation on cancel/reject) |
| POST | `/admin/events/{event_id}/checkin` | admin | Verify signed QR payload against live DB and atomically check in |

## Admin — Analytics (Owner-Scoped)

| Method | Path | Auth | Description |
|---|---|---|---|
| GET | `/admin/analytics/top-events` | admin | Top registered events |
| GET | `/admin/analytics/category-wise` | admin | Category-wise registration counts |
| GET | `/admin/analytics/monthly-trend` | admin | Monthly registration trend |
| GET | `/admin/analytics/summary` | admin | Total, pending, confirmed, checked-in, waitlisted, cancelled & rejected counts |

## WebSocket Endpoint

- `WS /ws` — broadcasts `REGISTRATION_UPDATE`, `EVENT_UPDATE`, and `TICKET_READY` events for live UI refresh.
