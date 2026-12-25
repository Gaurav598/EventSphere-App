import asyncio
from datetime import datetime, timedelta, timezone

import pytest
from bson import ObjectId

from app.background.ticket_generator import generate_ticket_for_registration
from app.background.ticket_queue import enqueue_ticket, process_ticket_job, retry_ticket
from app.core.security import create_ticket_payload
from app.db.mongo import get_database
from app.exceptions.handlers import AppException
from app.services.admin_service import AdminService
from app.services.registration_service import RegistrationService


async def _event(*, owner: ObjectId | None = None, capacity: int = 1, private: bool = False, waitlist: bool = False):
    db = get_database()
    event_id = ObjectId()
    now = datetime.now(timezone.utc)
    await db.events.insert_one({
        "_id": event_id,
        "name": "Reliability Event",
        "description": "Test",
        "category": "test",
        "location": "Online",
        "eventDate": now + timedelta(days=2),
        "registrationDeadline": now + timedelta(days=1),
        "capacity": capacity,
        "registeredCount": 0,
        "confirmedRegistrationIds": [],
        "nextWaitlistSequence": 0,
        "isRegistrationOpen": True,
        "isDeleted": False,
        "isPrivate": private,
        "inviteCode": "PRV-RELIABLE1" if private else None,
        "allowWaitlist": waitlist,
        "createdBy": owner or ObjectId(),
        "createdAt": now,
        "updatedAt": now,
        "categoryFields": {},
    })
    return event_id


@pytest.mark.asyncio
async def test_concurrent_registration_never_exceeds_capacity():
    event_id = await _event(capacity=1)
    results = await asyncio.gather(
        RegistrationService.register_user_for_event(str(ObjectId()), str(event_id)),
        RegistrationService.register_user_for_event(str(ObjectId()), str(event_id)),
        return_exceptions=True,
    )
    assert sum(isinstance(item, dict) and item["status"] == "confirmed" for item in results) == 1
    assert sum(isinstance(item, AppException) and item.code == "EVENT_FULL" for item in results) == 1
    event = await get_database().events.find_one({"_id": event_id})
    assert event["registeredCount"] == 1
    assert len(event["confirmedRegistrationIds"]) == 1


@pytest.mark.asyncio
async def test_private_approvals_compete_for_one_seat():
    owner = ObjectId()
    event_id = await _event(owner=owner, capacity=1, private=True)
    with pytest.raises(AppException) as exc:
        await RegistrationService.register_user_for_event(str(ObjectId()), str(event_id))
    assert exc.value.code == "PRIVATE_INVITE_REQUIRED"
    first = await RegistrationService.register_user_for_event(
        str(ObjectId()), str(event_id), invite_code="PRV-RELIABLE1"
    )
    second = await RegistrationService.register_user_for_event(
        str(ObjectId()), str(event_id), invite_code="PRV-RELIABLE1"
    )
    results = await asyncio.gather(
        AdminService.update_registration_status(first["registrationId"], "confirmed", str(owner)),
        AdminService.update_registration_status(second["registrationId"], "confirmed", str(owner)),
        return_exceptions=True,
    )
    assert sum(isinstance(item, dict) for item in results) == 1
    assert sum(isinstance(item, AppException) and item.code == "EVENT_FULL" for item in results) == 1
    statuses = [doc["status"] async for doc in get_database().registrations.find({"eventId": event_id})]
    assert sorted(statuses) == ["confirmed", "pending"]


@pytest.mark.asyncio
async def test_organizers_cannot_access_each_others_events():
    owner = ObjectId()
    outsider = ObjectId()
    event_id = await _event(owner=owner)
    registration = await RegistrationService.register_user_for_event(str(ObjectId()), str(event_id))
    with pytest.raises(AppException) as exc:
        await AdminService.get_event_registrations(str(event_id), str(outsider))
    assert exc.value.code == "EVENT_NOT_FOUND"
    with pytest.raises(AppException) as exc:
        await AdminService.update_registration_status(registration["registrationId"], "rejected", str(outsider))
    assert exc.value.code == "EVENT_NOT_FOUND"


@pytest.mark.asyncio
async def test_forged_wrong_event_and_duplicate_qr_scans_are_rejected():
    owner = ObjectId()
    other_owner = ObjectId()
    event_id = await _event(owner=owner)
    other_event_id = await _event(owner=other_owner)
    user_id = ObjectId()
    result = await RegistrationService.register_user_for_event(str(user_id), str(event_id))
    await generate_ticket_for_registration(result["registrationId"])
    ticket = await get_database().tickets.find_one({"registrationId": ObjectId(result["registrationId"])})

    forged = ticket["qrPayload"].replace(str(user_id), str(ObjectId()))
    with pytest.raises(AppException) as exc:
        await AdminService.checkin_attendee(str(event_id), forged, str(owner))
    assert exc.value.code == "INVALID_TICKET"

    with pytest.raises(AppException) as exc:
        await AdminService.checkin_attendee(str(other_event_id), ticket["qrPayload"], str(other_owner))
    assert exc.value.code == "WRONG_EVENT"

    first = await AdminService.checkin_attendee(str(event_id), ticket["qrPayload"], str(owner))
    assert first["status"] == "checked_in"
    with pytest.raises(AppException) as exc:
        await AdminService.checkin_attendee(str(event_id), ticket["qrPayload"], str(owner))
    assert exc.value.code == "ALREADY_CHECKED_IN"


@pytest.mark.asyncio
async def test_ticket_job_failure_is_durable_and_retryable(monkeypatch):
    event_id = await _event()
    user_id = ObjectId()
    result = await RegistrationService.register_user_for_event(str(user_id), str(event_id))
    registration_id = result["registrationId"]
    db = get_database()
    await db.tickets.delete_many({})
    await db.ticket_jobs.update_one(
        {"registrationId": ObjectId(registration_id)},
        {"$set": {"status": "pending", "attempts": 0, "nextAttemptAt": datetime.now(timezone.utc)}},
    )

    async def fail(_registration_id: str):
        raise RuntimeError("simulated worker crash")

    monkeypatch.setattr("app.background.ticket_queue.generate_ticket_for_registration", fail)
    assert await process_ticket_job(registration_id) is False
    job = await db.ticket_jobs.find_one({"registrationId": ObjectId(registration_id)})
    assert job["status"] == "retryable"
    registration = await db.registrations.find_one({"_id": ObjectId(registration_id)})
    assert registration["ticketStatus"] == "RETRYABLE"

    monkeypatch.setattr("app.background.ticket_queue.generate_ticket_for_registration", generate_ticket_for_registration)
    await retry_ticket(registration_id)
    assert await process_ticket_job(registration_id) is True
    assert await db.tickets.count_documents({"registrationId": ObjectId(registration_id)}) == 1


@pytest.mark.asyncio
async def test_cancellation_promotes_waitlist_without_overbooking():
    event_id = await _event(capacity=1, waitlist=True)
    first_user = ObjectId()
    first = await RegistrationService.register_user_for_event(str(first_user), str(event_id))
    second = await RegistrationService.register_user_for_event(str(ObjectId()), str(event_id))
    third = await RegistrationService.register_user_for_event(str(ObjectId()), str(event_id))
    assert [first["status"], second["status"], third["status"]] == ["confirmed", "waitlisted", "waitlisted"]

    await RegistrationService.cancel_registration(first["registrationId"], str(first_user))
    event = await get_database().events.find_one({"_id": event_id})
    assert event["registeredCount"] == 1
    statuses = [
        doc["status"]
        async for doc in get_database().registrations.find({"eventId": event_id}).sort("waitlistSequence", 1)
    ]
    assert statuses.count("confirmed") == 1
    assert statuses.count("waitlisted") == 1
    assert statuses.count("cancelled") == 1


@pytest.mark.asyncio
async def test_private_approval_ticket_and_post_confirmation_revocation(async_client, create_user):
    password = "strong-password"
    await create_user(
        name="Owner",
        email="owner-priv@example.com",
        password=password,
        role="admin",
    )
    owner_login = await async_client.post(
        "/api/v1/auth/login",
        json={"email": "owner-priv@example.com", "password": password},
    )
    owner_token = owner_login.json()["data"]["accessToken"]

    await async_client.post(
        "/api/v1/auth/register",
        json={
            "name": "Attendee",
            "email": "attendee-priv@example.com",
            "password": password,
        },
    )
    user_login = await async_client.post(
        "/api/v1/auth/login",
        json={"email": "attendee-priv@example.com", "password": password},
    )
    user_token = user_login.json()["data"]["accessToken"]

    now = datetime.now(timezone.utc)
    created = await async_client.post(
        "/api/v1/admin/events",
        json={
            "name": "Secret Summit",
            "description": "Invite only",
            "category": "conference",
            "location": "Bengaluru",
            "eventDate": (now + timedelta(days=10)).isoformat(),
            "registrationDeadline": (now + timedelta(days=9)).isoformat(),
            "capacity": 5,
            "isPrivate": True,
        },
        headers={"Authorization": f"Bearer {owner_token}"},
    )
    assert created.status_code == 201
    event_id = created.json()["data"]["_id"]
    invite_code = created.json()["data"]["inviteCode"]

    # Case-insensitive & trimmed invite lookup
    lookup = await async_client.get(f"/api/v1/events/invite/ {invite_code.lower()} ")
    assert lookup.status_code == 200
    assert lookup.json()["data"]["_id"] == event_id

    # Register for private event -> pending, NO ticket issued yet
    reg_res = await async_client.post(
        f"/api/v1/events/{event_id}/register",
        json={"inviteCode": invite_code.lower()},
        headers={"Authorization": f"Bearer {user_token}"},
    )
    assert reg_res.status_code == 201
    reg_data = reg_res.json()["data"]
    assert reg_data["status"] == "pending"
    assert reg_data["ticketStatus"] == "NOT_REQUIRED"
    reg_id = reg_data["registrationId"]

    no_ticket = await async_client.get(
        f"/api/v1/registrations/{reg_id}/ticket",
        headers={"Authorization": f"Bearer {user_token}"},
    )
    assert no_ticket.status_code == 409

    # Re-checking /registrations/me shows pending status
    mine_before = await async_client.get(
        "/api/v1/registrations/me",
        headers={"Authorization": f"Bearer {user_token}"},
    )
    assert mine_before.status_code == 200
    assert mine_before.json()["data"][0]["status"] == "pending"
    assert mine_before.json()["data"][0]["event"]["_id"] == event_id

    # Admin approves -> ticket is IMMEDIATELY READY (no waiting for poll)
    approve = await async_client.put(
        f"/api/v1/admin/registrations/{reg_id}/status",
        json={"status": "confirmed"},
        headers={"Authorization": f"Bearer {owner_token}"},
    )
    assert approve.status_code == 200
    assert approve.json()["data"]["status"] == "confirmed"
    assert approve.json()["data"]["ticketStatus"] == "READY"

    ticket_res = await async_client.get(
        f"/api/v1/registrations/{reg_id}/ticket",
        headers={"Authorization": f"Bearer {user_token}"},
    )
    assert ticket_res.status_code == 200
    saved_qr_screenshot = ticket_res.json()["data"]["qrPayload"]
    assert saved_qr_screenshot

    # Admin removes/cancels the user AFTER confirmation -> QR screenshot is INVALID
    cancel = await async_client.put(
        f"/api/v1/admin/registrations/{reg_id}/status",
        json={"status": "cancelled"},
        headers={"Authorization": f"Bearer {owner_token}"},
    )
    assert cancel.status_code == 200
    assert cancel.json()["data"]["status"] == "cancelled"

    revoked_fetch = await async_client.get(
        f"/api/v1/registrations/{reg_id}/ticket",
        headers={"Authorization": f"Bearer {user_token}"},
    )
    assert revoked_fetch.status_code == 409

    scan_old_screenshot = await async_client.post(
        f"/api/v1/admin/events/{event_id}/checkin",
        json={"ticketPayload": saved_qr_screenshot},
        headers={"Authorization": f"Bearer {owner_token}"},
    )
    assert scan_old_screenshot.status_code == 409
    assert scan_old_screenshot.json()["error"]["code"] == "INVALID_TICKET"


@pytest.mark.asyncio
async def test_public_registration_issues_ticket_immediately(async_client, create_user):
    password = "strong-password"
    await create_user(
        name="Owner",
        email="owner-pub@example.com",
        password=password,
        role="admin",
    )
    owner_token = (
        await async_client.post(
            "/api/v1/auth/login",
            json={"email": "owner-pub@example.com", "password": password},
        )
    ).json()["data"]["accessToken"]

    await async_client.post(
        "/api/v1/auth/register",
        json={
            "name": "Attendee",
            "email": "attendee-pub@example.com",
            "password": password,
        },
    )
    user_token = (
        await async_client.post(
            "/api/v1/auth/login",
            json={"email": "attendee-pub@example.com", "password": password},
        )
    ).json()["data"]["accessToken"]

    now = datetime.now(timezone.utc)
    event_id = (
        await async_client.post(
            "/api/v1/admin/events",
            json={
                "name": "Public Meetup",
                "description": "Open to all",
                "category": "meetup",
                "location": "Online",
                "eventDate": (now + timedelta(days=5)).isoformat(),
                "registrationDeadline": (now + timedelta(days=4)).isoformat(),
                "capacity": 10,
            },
            headers={"Authorization": f"Bearer {owner_token}"},
        )
    ).json()["data"]["_id"]

    reg_res = await async_client.post(
        f"/api/v1/events/{event_id}/register",
        headers={"Authorization": f"Bearer {user_token}"},
    )
    assert reg_res.status_code == 201
    assert reg_res.json()["data"]["status"] == "confirmed"
    assert reg_res.json()["data"]["ticketStatus"] == "READY"
    reg_id = reg_res.json()["data"]["registrationId"]

    ticket_res = await async_client.get(
        f"/api/v1/registrations/{reg_id}/ticket",
        headers={"Authorization": f"Bearer {user_token}"},
    )
    assert ticket_res.status_code == 200
    assert ticket_res.json()["data"]["ticketStatus"] == "READY"
    assert ticket_res.json()["data"]["qrPayload"]


@pytest.mark.asyncio
async def test_cancelled_user_can_reregister_and_old_qr_stays_invalid(async_client, create_user):
    password = "strong-password"
    await create_user(
        name="Owner",
        email="owner-rereg@example.com",
        password=password,
        role="admin",
    )
    owner_token = (
        await async_client.post(
            "/api/v1/auth/login",
            json={"email": "owner-rereg@example.com", "password": password},
        )
    ).json()["data"]["accessToken"]

    await async_client.post(
        "/api/v1/auth/register",
        json={
            "name": "Attendee",
            "email": "attendee-rereg@example.com",
            "password": password,
        },
    )
    user_token = (
        await async_client.post(
            "/api/v1/auth/login",
            json={"email": "attendee-rereg@example.com", "password": password},
        )
    ).json()["data"]["accessToken"]

    now = datetime.now(timezone.utc)
    # 1. Public event cancel + re-register + old QR stays invalid
    pub_id = (
        await async_client.post(
            "/api/v1/admin/events",
            json={
                "name": "Public Re-reg",
                "description": "Test re-registration",
                "category": "workshop",
                "location": "Online",
                "eventDate": (now + timedelta(days=6)).isoformat(),
                "registrationDeadline": (now + timedelta(days=5)).isoformat(),
                "capacity": 5,
            },
            headers={"Authorization": f"Bearer {owner_token}"},
        )
    ).json()["data"]["_id"]

    r1 = await async_client.post(
        f"/api/v1/events/{pub_id}/register",
        headers={"Authorization": f"Bearer {user_token}"},
    )
    assert r1.status_code == 201
    reg_id = r1.json()["data"]["registrationId"]
    t1 = (
        await async_client.get(
            f"/api/v1/registrations/{reg_id}/ticket",
            headers={"Authorization": f"Bearer {user_token}"},
        )
    ).json()["data"]["qrPayload"]

    cancel_pub = await async_client.put(
        f"/api/v1/admin/registrations/{reg_id}/status",
        json={"status": "cancelled"},
        headers={"Authorization": f"Bearer {owner_token}"},
    )
    assert cancel_pub.status_code == 200

    # User re-registers -> succeeds (NOT 409 ALREADY_REGISTERED) with fresh QR
    r2 = await async_client.post(
        f"/api/v1/events/{pub_id}/register",
        headers={"Authorization": f"Bearer {user_token}"},
    )
    assert r2.status_code == 201
    assert r2.json()["data"]["status"] == "confirmed"
    assert r2.json()["data"]["ticketStatus"] == "READY"
    t2 = (
        await async_client.get(
            f"/api/v1/registrations/{reg_id}/ticket",
            headers={"Authorization": f"Bearer {user_token}"},
        )
    ).json()["data"]["qrPayload"]
    assert t2 != t1

    # Old screenshot QR t1 MUST STILL be rejected even after re-registration
    old_scan = await async_client.post(
        f"/api/v1/admin/events/{pub_id}/checkin",
        json={"ticketPayload": t1},
        headers={"Authorization": f"Bearer {owner_token}"},
    )
    assert old_scan.status_code == 409
    assert old_scan.json()["error"]["code"] == "INVALID_TICKET"

    # New QR t2 succeeds
    new_scan = await async_client.post(
        f"/api/v1/admin/events/{pub_id}/checkin",
        json={"ticketPayload": t2},
        headers={"Authorization": f"Bearer {owner_token}"},
    )
    assert new_scan.status_code == 200
    assert new_scan.json()["data"]["status"] == "checked_in"

    # 2. Private event cancel after approval + re-register -> pending -> approve -> new QR
    priv_created = (
        await async_client.post(
            "/api/v1/admin/events",
            json={
                "name": "Private Re-reg",
                "description": "Private test",
                "category": "conference",
                "location": "Delhi",
                "eventDate": (now + timedelta(days=7)).isoformat(),
                "registrationDeadline": (now + timedelta(days=6)).isoformat(),
                "capacity": 5,
                "isPrivate": True,
            },
            headers={"Authorization": f"Bearer {owner_token}"},
        )
    ).json()["data"]
    priv_id = priv_created["_id"]
    invite_code = priv_created["inviteCode"]

    pr1 = await async_client.post(
        f"/api/v1/events/{priv_id}/register",
        json={"inviteCode": invite_code},
        headers={"Authorization": f"Bearer {user_token}"},
    )
    assert pr1.status_code == 201
    priv_reg_id = pr1.json()["data"]["registrationId"]

    assert (
        await async_client.put(
            f"/api/v1/admin/registrations/{priv_reg_id}/status",
            json={"status": "confirmed"},
            headers={"Authorization": f"Bearer {owner_token}"},
        )
    ).status_code == 200
    pt1 = (
        await async_client.get(
            f"/api/v1/registrations/{priv_reg_id}/ticket",
            headers={"Authorization": f"Bearer {user_token}"},
        )
    ).json()["data"]["qrPayload"]

    assert (
        await async_client.put(
            f"/api/v1/admin/registrations/{priv_reg_id}/status",
            json={"status": "cancelled"},
            headers={"Authorization": f"Bearer {owner_token}"},
        )
    ).status_code == 200

    # User re-registers with same invite code -> goes back to pending (no ticket yet)
    pr2 = await async_client.post(
        f"/api/v1/events/{priv_id}/register",
        json={"inviteCode": invite_code},
        headers={"Authorization": f"Bearer {user_token}"},
    )
    assert pr2.status_code == 201
    assert pr2.json()["data"]["status"] == "pending"
    assert pr2.json()["data"]["ticketStatus"] == "NOT_REQUIRED"
    assert (
        await async_client.get(
            f"/api/v1/registrations/{priv_reg_id}/ticket",
            headers={"Authorization": f"Bearer {user_token}"},
        )
    ).status_code == 409

    # Admin re-approves -> brand new QR issued, old screenshot stays dead
    reapprove = await async_client.put(
        f"/api/v1/admin/registrations/{priv_reg_id}/status",
        json={"status": "confirmed"},
        headers={"Authorization": f"Bearer {owner_token}"},
    )
    assert reapprove.status_code == 200
    assert reapprove.json()["data"]["ticketStatus"] == "READY"
    pt2 = (
        await async_client.get(
            f"/api/v1/registrations/{priv_reg_id}/ticket",
            headers={"Authorization": f"Bearer {user_token}"},
        )
    ).json()["data"]["qrPayload"]
    assert pt2 != pt1

    assert (
        await async_client.post(
            f"/api/v1/admin/events/{priv_id}/checkin",
            json={"ticketPayload": pt1},
            headers={"Authorization": f"Bearer {owner_token}"},
        )
    ).status_code == 409
    assert (
        await async_client.post(
            f"/api/v1/admin/events/{priv_id}/checkin",
            json={"ticketPayload": pt2},
            headers={"Authorization": f"Bearer {owner_token}"},
        )
    ).status_code == 200


@pytest.mark.asyncio
async def test_admin_can_reopen_closed_event_until_deadline(async_client, create_user):
    password = "strong-password"
    await create_user(
        name="Owner",
        email="owner-reopen@example.com",
        password=password,
        role="admin",
    )
    owner_token = (
        await async_client.post(
            "/api/v1/auth/login",
            json={"email": "owner-reopen@example.com", "password": password},
        )
    ).json()["data"]["accessToken"]

    now = datetime.now(timezone.utc)
    event_id = (
        await async_client.post(
            "/api/v1/admin/events",
            json={
                "name": "Reopenable Event",
                "description": "Close & reopen test",
                "category": "workshop",
                "location": "Online",
                "eventDate": (now + timedelta(days=5)).isoformat(),
                "registrationDeadline": (now + timedelta(days=4)).isoformat(),
                "capacity": 10,
            },
            headers={"Authorization": f"Bearer {owner_token}"},
        )
    ).json()["data"]["_id"]

    # Close registration
    close_res = await async_client.patch(
        f"/api/v1/admin/events/{event_id}/close-registration",
        headers={"Authorization": f"Bearer {owner_token}"},
    )
    assert close_res.status_code == 200
    assert (await async_client.get(f"/api/v1/events/{event_id}")).json()["data"]["isRegistrationOpen"] is False

    # Reopen before deadline -> succeeds
    reopen_res = await async_client.patch(
        f"/api/v1/admin/events/{event_id}/reopen-registration",
        headers={"Authorization": f"Bearer {owner_token}"},
    )
    assert reopen_res.status_code == 200
    assert (await async_client.get(f"/api/v1/events/{event_id}")).json()["data"]["isRegistrationOpen"] is True

    # Force deadline into the past -> close & reopen must fail with 400
    from bson import ObjectId
    await get_database().events.update_one(
        {"_id": ObjectId(event_id)},
        {"$set": {"isRegistrationOpen": False, "registrationDeadline": now - timedelta(hours=1)}},
    )
    reopen_late = await async_client.patch(
        f"/api/v1/admin/events/{event_id}/reopen-registration",
        headers={"Authorization": f"Bearer {owner_token}"},
    )
    assert reopen_late.status_code == 400
    assert reopen_late.json()["error"]["code"] == "REGISTRATION_DEADLINE_PASSED"
