"""v17 — block / report / feedback."""
import pytest
from httpx import AsyncClient


async def make_user(client: AsyncClient, name: str):
    await client.post("/api/v1/auth/register", json={
        "email": f"{name}@t.com", "username": name, "full_name": name.title(),
        "password": "testpass123", "password_confirm": "testpass123",
    })
    resp = await client.post("/api/v1/auth/login", data={"username": f"{name}@t.com", "password": "testpass123"})
    token = resp.json()["access_token"]
    h = {"Authorization": f"Bearer {token}"}
    me = (await client.get("/api/v1/auth/me", headers=h)).json()
    return h, me["id"]


@pytest.mark.asyncio
async def test_block_flow_and_enforcement(client: AsyncClient):
    ha, a = await make_user(client, "alice")
    hb, b = await make_user(client, "bobby")

    # follow first, then block -> follow is dropped
    assert (await client.post(f"/api/v1/users/{b}/follow", headers=ha)).status_code == 200
    r = await client.post(f"/api/v1/blocks/{b}", headers=ha)
    assert r.status_code == 201
    assert [u["id"] for u in (await client.get("/api/v1/blocks", headers=ha)).json()] == [b]
    assert (await client.get(f"/api/v1/users/{a}/followers")).json() == []

    # blocking twice is idempotent
    assert (await client.post(f"/api/v1/blocks/{b}", headers=ha)).status_code == 201

    # both directions are denied
    assert (await client.post(f"/api/v1/users/{b}/follow", headers=ha)).status_code == 403
    assert (await client.post(f"/api/v1/users/{a}/follow", headers=hb)).status_code == 403
    assert (await client.post(f"/api/v1/messages/conversations/{b}", headers=ha)).status_code == 403
    r = await client.post("/api/v1/sparring/requests", json={"recipient_id": a}, headers=hb)
    assert r.status_code == 403

    # blocked user disappears from search for the blocker, and vice versa
    found = (await client.get("/api/v1/search/?q=bobby", headers=ha)).json()["users"]
    assert found == []
    found = (await client.get("/api/v1/search/?q=alice", headers=hb)).json()["users"]
    assert found == []
    # anonymous search still works
    assert len((await client.get("/api/v1/search/?q=bobby")).json()["users"]) == 1

    # unblock restores everything
    assert (await client.delete(f"/api/v1/blocks/{b}", headers=ha)).status_code == 204
    assert (await client.get("/api/v1/blocks", headers=ha)).json() == []
    assert (await client.post(f"/api/v1/users/{b}/follow", headers=ha)).status_code == 200


@pytest.mark.asyncio
async def test_block_self_and_unknown(client: AsyncClient):
    ha, a = await make_user(client, "alice")
    assert (await client.post(f"/api/v1/blocks/{a}", headers=ha)).status_code == 400
    assert (await client.post("/api/v1/blocks/9999", headers=ha)).status_code == 404


@pytest.mark.asyncio
async def test_blocked_user_cannot_message(client: AsyncClient):
    ha, a = await make_user(client, "alice")
    hb, b = await make_user(client, "bobby")
    conv = (await client.post(f"/api/v1/messages/conversations/{b}", headers=ha))
    assert conv.status_code == 200
    cid = conv.json()["conversation_id"]
    await client.post(f"/api/v1/blocks/{a}", headers=hb)
    r = await client.post(f"/api/v1/messages/conversations/{cid}/messages", json={"content": "hi"}, headers=ha)
    assert r.status_code == 403
    assert (await client.get("/api/v1/messages/conversations", headers=hb)).json() == []


@pytest.mark.asyncio
async def test_report_and_feedback(client: AsyncClient):
    ha, a = await make_user(client, "alice")
    hb, b = await make_user(client, "bobby")

    r = await client.post("/api/v1/reports", json={"target_type": "user", "target_id": b, "reason": "spam"}, headers=ha)
    assert r.status_code == 201
    assert (await client.post("/api/v1/reports", json={"target_type": "user", "target_id": a, "reason": "spam"}, headers=ha)).status_code == 400
    assert (await client.post("/api/v1/reports", json={"target_type": "post", "target_id": 999, "reason": "spam"}, headers=ha)).status_code == 404
    assert (await client.post("/api/v1/reports", json={"target_type": "user", "target_id": b, "reason": "nope"}, headers=ha)).status_code == 422
    assert (await client.post("/api/v1/reports", json={"target_type": "user", "target_id": b, "reason": "spam"})).status_code == 401

    r = await client.post("/api/v1/feedback", json={"category": "idea", "message": "Add video calls", "rating": 4, "app_version": "0.1.0", "platform": "android"}, headers=ha)
    assert r.status_code == 201
    assert (await client.post("/api/v1/feedback", json={"message": "x"}, headers=ha)).status_code == 422
    assert (await client.post("/api/v1/feedback", json={"message": "hello", "rating": 9}, headers=ha)).status_code == 422
