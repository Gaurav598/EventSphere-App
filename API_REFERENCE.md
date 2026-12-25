# API Reference

All JSON endpoints use `/api/v1`. Protected routes require `Authorization: Bearer <JWT>`. Success responses use `{success, data, message}`; domain failures use `{success:false,error:{code,message}}`. Default `CORS_ORIGINS` allows `localhost`/`127.0.0.1` on ports `80`, `3000`, and `8085`. `eventEndDate` is optional on event creation and update (`None` defaults to one hour for `.ics` calendar export).

## Authentication

| Method | Path | Purpose |
|---|---|---|
| POST | `/auth/register` | Create attendee or invited organizer. Organizer role requires `organizerCode` matching `ORGANIZER_SIGNUP_CODE`. |
| POST | `/auth/login` | Issue access token (rate-limited). Unknown email and wrong password both return generic invalid credentials. |
| GET/PUT | `/auth/me` | Read or update the authenticated profile (name / password). |
| DELETE | `/auth/me` | Permanently delete the authenticated account (requires `{ "password": "..." }`). Cascades: cancels active registrations, releases seats & promotes waitlists, invalidates tickets, removes favorites, and soft-deletes owned organizer events. |

## Discovery and attendee actions

| Method | Path | Purpose |
|---|---|---|
| GET | `/events` | Paginated public events; supports category, location, date range and availability. |
| GET | `/events/search` | Paginated text search with date and availability filters. |
| GET | `/events/{id}` | Event details. Organizer invite secrets are never returned. |
| GET | `/events/invite/{code}` | Case-insensitive, whitespace-trimmed lookup for a private invite without echoing the invite code. |
| GET | `/events/{id}/calendar` | Standards-compatible iCalendar download with UTC start/end. Missing end falls back to one hour. |
| POST | `/events/{id}/register` | Create pending (private), confirmed (public, immediate fast-path ticket generation), or waitlisted registration. Private events require matching `inviteCode` in the body. Cancelled registrations can safely re-register; rejected requests return `409 REGISTRATION_REJECTED`. |
| GET | `/registrations/me` | Registration history with event object (including `isDeleted`), waitlist position, and ticket status. |
| DELETE | `/registrations/{id}` | Idempotently cancel an eligible registration, invalidate all issued tickets, cancel open ticket jobs, and promote the next waitlisted attendee. |
| GET | `/registrations/{id}/ticket` | Return an owned, valid (`isValid: true`) issued v2 signed ticket only. |
| POST | `/registrations/{id}/ticket/retry` | Requeue an eligible failed/retryable ticket job. |
| GET | `/favorites` | Current user's accessible favorite events. |
| POST/DELETE | `/events/{id}/favorite` | Idempotently add/remove favorite. |

Registration response example (public confirmed):

```json
{
  "registrationId": "...",
  "status": "confirmed",
  "ticketStatus": "READY"
}
```

## Organizer actions

Every route below is scoped to `events.createdBy == current organizer`.

| Method | Path | Purpose |
|---|---|---|
| GET/POST | `/admin/events` | List owned events or create one (max 3 active events per organizer). |
| PUT/DELETE | `/admin/events/{id}` | Edit or soft-delete/cancel an owned event. |
| PATCH | `/admin/events/{id}/close-registration` | Close new registrations manually. |
| PATCH | `/admin/events/{id}/reopen-registration` | Reopen a closed event while `registrationDeadline >= now` and `eventDate > now`. Returns `400 REGISTRATION_DEADLINE_PASSED` or `EVENT_STARTED` otherwise. |
| GET | `/admin/events/{id}/registrations` | All registration lifecycle states and ticket status. |
| GET | `/admin/events/{id}/registrations/export` | Authorized CSV export (formula-injection hardened). |
| PUT | `/admin/registrations/{id}/status` | `confirmed`, `rejected` or `cancelled`. Approving a private request immediately runs fast-path ticket generation and returns `ticketStatus: "READY"`. Cancelling invalidates all tickets (`isValid: false`), cancels open ticket jobs, releases seat, and promotes waitlist. |
| POST | `/admin/events/{id}/checkin` | Validate v1/v2 signed `ticketPayload` against live MongoDB ticket (`isValid: true`) and registration (`status == "confirmed"`), then atomically check in. Raw registration IDs and revoked screenshots are rejected. |
| GET | `/admin/analytics/summary` | Owned-event status and attendance counts. |
| GET | `/admin/analytics/top-events` | Owned-event ranking using real confirmed/checked-in registrations. |
| GET | `/admin/analytics/category-wise` | Owned-event category counts. |
| GET | `/admin/analytics/monthly-trend` | Owned-event registration trend. |

## Realtime WebSocket Events (`/ws`)

Broadcast payloads used by `EventProvider`, `TicketProvider`, `AdminProvider`, and `EventRegistrationsScreen`:

- `{"type": "REGISTRATION_UPDATE", "eventId": "..."}` — emitted on registration, re-registration, approval, rejection, cancellation, waitlist promotion, check-in, and account deletion.
- `{"type": "EVENT_UPDATE", "eventId": "..."}` — emitted on event create, edit, delete, close, reopen, and account deletion.
- `{"type": "TICKET_READY", "registrationId": "..."}` — emitted when a durable ticket job completes.

Important check-in & registration error codes include `INVALID_TICKET`, `WRONG_EVENT`, `INVALID_TICKET_OWNER`, `ALREADY_CHECKED_IN`, `TICKET_EXPIRED`, `INVALID_STATUS`, `CHECKIN_CONFLICT`, `ALREADY_REGISTERED`, `REGISTRATION_REJECTED`, `REGISTRATION_DEADLINE_PASSED`, `EVENT_STARTED`, and `INVALID_PASSWORD`.
