import pytest
from httpx import AsyncClient


@pytest.mark.asyncio
async def test_register_and_login_flow(async_client: AsyncClient):
    registration = {
        "name": "Test User",
        "email": "testuser@example.com",
        "password": "password123",
    }
    response = await async_client.post(
        "/api/v1/auth/register",
        json=registration,
    )
    assert response.status_code == 201
    assert response.json()["data"]["role"] == "user"

    duplicate = await async_client.post(
        "/api/v1/auth/register",
        json=registration,
    )
    assert duplicate.status_code == 409

    login = await async_client.post(
        "/api/v1/auth/login",
        json={
            "email": "TESTUSER@example.com",
            "password": "password123",
        },
    )
    assert login.status_code == 200
    token = login.json()["data"]["accessToken"]

    profile = await async_client.get(
        "/api/v1/auth/me",
        headers={"Authorization": f"Bearer {token}"},
    )
    assert profile.status_code == 200
    assert profile.json()["data"]["email"] == "testuser@example.com"


@pytest.mark.asyncio
async def test_public_registration_cannot_assign_admin_role(
    async_client: AsyncClient,
):
    response = await async_client.post(
        "/api/v1/auth/register",
        json={
            "name": "Unauthorized Admin",
            "email": "not-admin@example.com",
            "password": "password123",
            "role": "admin",
        },
    )
    assert response.status_code == 403
    assert response.json()["error"]["code"] == "ORGANIZER_SIGNUP_FORBIDDEN"


@pytest.mark.asyncio
async def test_organizer_registration_requires_matching_code(
    async_client: AsyncClient,
    monkeypatch: pytest.MonkeyPatch,
):
    from app.core.config import settings

    monkeypatch.setattr(settings, "ORGANIZER_SIGNUP_CODE", "super-secret-organizer-code")
    wrong_code = await async_client.post(
        "/api/v1/auth/register",
        json={
            "name": "Wrong Code Admin",
            "email": "wrong-code@example.com",
            "password": "password123",
            "role": "admin",
            "organizerCode": "wrong-organizer-code",
        },
    )
    assert wrong_code.status_code == 403
    assert wrong_code.json()["error"]["code"] == "ORGANIZER_SIGNUP_FORBIDDEN"

    invited = await async_client.post(
        "/api/v1/auth/register",
        json={
            "name": "Invited Organizer",
            "email": "invited-admin@example.com",
            "password": "password123",
            "role": "admin",
            "organizerCode": "super-secret-organizer-code",
        },
    )
    assert invited.status_code == 201
    assert invited.json()["data"]["role"] == "admin"


@pytest.mark.asyncio
async def test_delete_account_requires_password_and_cleans_up(async_client: AsyncClient):
    from datetime import datetime, timedelta, timezone
    from app.db.mongo import get_database

    await async_client.post(
        "/api/v1/auth/register",
        json={"name": "Bye User", "email": "bye@example.com", "password": "password123"},
    )
    token = (
        await async_client.post(
            "/api/v1/auth/login",
            json={"email": "bye@example.com", "password": "password123"},
        )
    ).json()["data"]["accessToken"]

    db = get_database()
    now = datetime.now(timezone.utc)
    from bson import ObjectId
    event_id = ObjectId()
    await db.events.insert_one({
        "_id": event_id,
        "name": "Open Event",
        "description": "Desc",
        "category": "meetup",
        "location": "Online",
        "eventDate": now + timedelta(days=5),
        "registrationDeadline": now + timedelta(days=4),
        "capacity": 5,
        "registeredCount": 0,
        "confirmedRegistrationIds": [],
        "nextWaitlistSequence": 0,
        "isRegistrationOpen": True,
        "isDeleted": False,
        "isPrivate": False,
        "allowWaitlist": True,
        "createdBy": ObjectId(),
        "createdAt": now,
        "updatedAt": now,
        "categoryFields": {},
    })
    reg_res = await async_client.post(
        f"/api/v1/events/{event_id}/register",
        headers={"Authorization": f"Bearer {token}"},
    )
    assert reg_res.status_code == 201
    reg_id = ObjectId(reg_res.json()["data"]["registrationId"])

    wrong = await async_client.request(
        "DELETE",
        "/api/v1/auth/me",
        json={"password": "wrong-password"},
        headers={"Authorization": f"Bearer {token}"},
    )
    assert wrong.status_code == 401

    deleted = await async_client.request(
        "DELETE",
        "/api/v1/auth/me",
        json={"password": "password123"},
        headers={"Authorization": f"Bearer {token}"},
    )
    assert deleted.status_code == 200
    assert await db.users.find_one({"email": "bye@example.com"}) is None
    assert (await db.registrations.find_one({"_id": reg_id}))["status"] == "cancelled"
    assert (await db.events.find_one({"_id": event_id}))["registeredCount"] == 0
    assert (await db.tickets.find_one({"registrationId": reg_id}))["isValid"] is False

    # Deleted token can no longer access /me
    me = await async_client.get("/api/v1/auth/me", headers={"Authorization": f"Bearer {token}"})
    assert me.status_code == 401
