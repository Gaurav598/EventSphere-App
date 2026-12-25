# Registration, Capacity and Ticketing

## Registration state machine

```text
                         private event
new ------------------------> pending ----approve----> processing
 |                                |                       |
 | public                         +----reject----> rejected|
 v                                                        v
processing --seat reserved--------------------------> confirmed
    |                                                      |
    | full + waitlist enabled                              +--> checked_in
    v                                                      |
waitlisted --atomic promotion claim--> processing          +--> cancelled
    |                                                      |
    +---------------- cancel ------------------------------> cancelled

pending --attendee/organizer cancel--> cancelled
confirmed --attendee/organizer cancel--> cancelled + invalidate tickets + release seat + promote next

cancelled --user re-registers (public)--> processing -> confirmed / waitlisted
cancelled --user re-registers (private + valid invite code)--> pending (no ticket until re-approved)
rejected  --user re-registers--> blocked (409 REGISTRATION_REJECTED)
```

`processing` is an internal recoverable state. API clients normally observe `pending`, `waitlisted`, `confirmed`, `checked_in`, `cancelled` or `rejected`.

## Capacity & Re-registration invariants

For an active event:

```text
registeredCount == len(confirmedRegistrationIds)
registeredCount <= capacity
```

- The registration `_id` is the seat-reservation token. Reserving a seat atomically checks capacity, adds that token, and increments `registeredCount` in one document update.
- A unique `(userId, eventId)` index prevents duplicate active registrations under concurrency.
- Re-registration after `cancelled` atomically transitions the existing document (`find_one_and_update` matching `status: "cancelled"`), resets timestamps/status/error fields, ensures previous tickets stay `isValid: false`, and clears open ticket jobs before resuming the normal flow.
- Organizers can **close** registrations manually and **reopen** them via `PATCH /api/v1/admin/events/{id}/reopen-registration` as long as `registrationDeadline >= now` and `eventDate > now`.

## Private event visibility rules

- Before organizer approval (`pending`), during `waitlisted`, or after `cancelled`/`rejected`, a private event **does not appear** on the attendee's main Discovery dashboard and **no QR ticket** is issued.
- Once approved (`confirmed` / `checked_in`), the private event appears automatically on the attendee's dashboard via live WebSocket refresh, and their signed QR pass is immediately ready.
- Re-entering the invite code always reflects the attendee's true current registration status on the event details page.

## Waitlist policy

- Waitlisting is configurable per event with `allowWaitlist`.
- Public registration at capacity receives a monotonically increasing `waitlistSequence`.
- When a confirmed seat is released (cancellation or account deletion), the earliest waiting registration is atomically claimed, reserved, confirmed, and fast-path ticketed.
- Private-event requests remain `pending` for explicit organizer approval; a full event leaves approval pending rather than silently overbooking.

## Ticket status & QR invalidation

- `NOT_REQUIRED`: registration is not currently ticket-eligible (`pending`, `waitlisted`, `cancelled`, `rejected`).
- `PENDING`: durable job exists and generation has not completed (fast-path normally transitions directly to `READY`).
- `READY`: a valid issued v2 ticket exists with a unique cryptographic `nonce`.
- `RETRYABLE`: generation failed and remains eligible for automatic/manual retry.
- `FAILED`: retry limit was exhausted; the attendee may explicitly requeue.

Cancellation/removal sets `isValid: false` on all tickets and cancels open `ticket_jobs`. Because re-issuance generates a brand-new v2 `nonce` and increments `ticketVersion`, old screenshots **never** validate at check-in even if the attendee re-registers within the same second.

## Counts

- `registeredCount`: confirmed plus checked-in seats; pending, waitlisted, cancelled, and rejected do not consume capacity.
- Organizer analytics separately expose pending, waitlisted, confirmed (including checked-in capacity), checked-in, rejected, and cancelled counts.
- CSV export includes registration state, ticket state, and check-in time.
