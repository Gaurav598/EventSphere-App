# 10 — Testing Strategy

## Current Verified Status (2026-12-25)

- **Backend (`docker exec eventsphere-app-fastapi-1 pytest -v`)**: **22/22 passed** (`2.66s`)
- **Frontend (`flutter analyze --no-pub`)**: **0 errors, 0 warnings** (`50 info` notices)
- **Frontend (`flutter test --no-pub`)**: **1/1 passed** (`App smoke test`)

## Tooling

- **Pytest** + `pytest-asyncio` + `httpx.AsyncClient`
- `mongomock_motor` (async mock MongoDB with partial unique index created directly via `create_index`)
- `fakeredis` (Redis rate limiting & caching tests)
- `flutter_test` for frontend smoke testing

## Actual Test Suite Structure

```
backend/tests/
├── conftest.py
├── unit/
│   ├── test_event_capacity.py       # Capacity limit & duplicate registration rollback
│   └── test_security.py             # Argon2 hashing, JWT round-trip/expiry, v2 QR nonce uniqueness & tamper detection
└── integration/
    ├── test_auth_flow.py            # Register/login, organizer invite code, password-verified delete account + cleanup
    ├── test_rate_limiting.py        # Redis login rate limiting (429)
    ├── test_registration_flow.py    # End-to-end event creation, registration, ticket retrieval
    └── test_reliability_security.py # Capacity races, private approval competition, organizer isolation,
                                     # forged/wrong-event/duplicate QR rejection, ticket job retry durability,
                                     # waitlist promotion, instant public/private ticket issuance,
                                     # post-confirmation screenshot QR revocation, cancel -> re-register,
                                     # reopen closed event (before & after deadline)

frontend/test/
└── widget_test.dart                 # App smoke test with full Provider tree
```

## Running Tests

```bash
# Backend
docker compose exec fastapi pytest -v

# Frontend
cd frontend
flutter analyze --no-pub
flutter test --no-pub
```

For full live-stack verification (real MongoDB concurrency, WebSockets, camera QR scanning, offline display), see [`MANUAL_TESTING_GUIDE.md`](../MANUAL_TESTING_GUIDE.md).
