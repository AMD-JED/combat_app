"""v19: coach training programs (followers only, free)."""
import pytest
from httpx import AsyncClient


async def user(client: AsyncClient, name: str, coach: bool = False):
    await client.post("/api/v1/auth/register", json={
        "email": f"{name}@test.com", "username": name, "full_name": f"User {name}",
        "password": "testpass123", "password_confirm": "testpass123",
    })
    token = (await client.post("/api/v1/auth/login", data={
        "username": f"{name}@test.com", "password": "testpass123"})).json()["access_token"]
    h = {"Authorization": f"Bearer {token}"}
    if coach:
        await client.patch("/api/v1/users/me", json={"is_coach": True}, headers=h)
    me = (await client.get("/api/v1/auth/me", headers=h)).json()
    return h, me["id"]


DAY = {"title": "Jab day", "exercises": [
    {"name": "Jab", "sets": 3, "reps": "3 min", "rest_seconds": 60},
    {"name": "Rope", "video_url": "https://example.com/v"},
]}


async def program(client, coach_h, publish=True):
    pid = (await client.post("/api/v1/programs/", json={"title": "Boxing 101"}, headers=coach_h)).json()["id"]
    url = f"/api/v1/programs/{pid}"
    assert (await client.put(f"{url}/days/1/1", json=DAY, headers=coach_h)).status_code == 200
    if publish:
        assert (await client.patch(url, json={"is_published": True}, headers=coach_h)).status_code == 200
    return url


@pytest.mark.asyncio
async def test_only_coaches_create_and_empty_cannot_publish(strict_client: AsyncClient):
    c = strict_client
    athlete, _ = await user(c, "pg_a1")
    coach, _ = await user(c, "pg_c1", coach=True)
    assert (await c.post("/api/v1/programs/", json={"title": "No"}, headers=athlete)).status_code == 403
    pid = (await c.post("/api/v1/programs/", json={"title": "Empty"}, headers=coach)).json()["id"]
    r = await c.patch(f"/api/v1/programs/{pid}", json={"is_published": True}, headers=coach)
    assert r.status_code == 400


@pytest.mark.asyncio
async def test_followers_only_and_drafts_hidden(strict_client: AsyncClient):
    c = strict_client
    coach, coach_id = await user(c, "pg_c2", coach=True)
    fan, _ = await user(c, "pg_f2")
    url = await program(c, coach, publish=False)
    await c.post(f"/api/v1/users/{coach_id}/follow", headers=fan)
    assert (await c.get(url, headers=fan)).status_code == 404  # draft
    await c.patch(url, json={"is_published": True}, headers=coach)
    body = (await c.get(url, headers=fan)).json()
    assert [e["name"] for e in body["days"][0]["exercises"]] == ["Jab", "Rope"]
    assert len((await c.get("/api/v1/programs/", headers=fan)).json()) == 1

    await c.post(f"/api/v1/users/{coach_id}/follow", headers=fan)  # unfollow
    assert (await c.get(url, headers=fan)).status_code == 404
    assert (await c.post(f"{url}/enroll", headers=fan)).status_code == 404
    assert (await c.get("/api/v1/programs/", headers=fan)).json() == []


@pytest.mark.asyncio
async def test_enrol_progress_survives_edit_and_delete(strict_client: AsyncClient):
    c = strict_client
    coach, coach_id = await user(c, "pg_c3", coach=True)
    fan, _ = await user(c, "pg_f3")
    url = await program(c, coach)
    await c.post(f"/api/v1/users/{coach_id}/follow", headers=fan)
    day_id = (await c.get(url, headers=fan)).json()["days"][0]["id"]

    assert (await c.post(f"{url}/days/{day_id}/complete", headers=fan)).status_code == 403
    assert (await c.post(f"{url}/enroll", headers=fan)).status_code == 201
    assert (await c.post(f"{url}/enroll", headers=fan)).status_code == 400
    r = await c.post(f"{url}/days/{day_id}/complete", headers=fan)
    assert r.json()["completed_count"] == 1
    assert (await c.put(f"{url}/days/1/1", json=DAY, headers=fan)).status_code == 403

    await c.put(f"{url}/days/1/1", json={"exercises": [{"name": "Cross"}]}, headers=coach)
    body = (await c.get(url, headers=fan)).json()
    assert body["days"][0]["completed"] is True
    assert [e["name"] for e in body["days"][0]["exercises"]] == ["Cross"]
    enrolled = (await c.get("/api/v1/programs/?scope=enrolled", headers=fan)).json()
    assert enrolled[0]["completed_count"] == 1

    r = await c.delete(f"{url}/days/1/1", headers=coach)
    assert r.json()["is_published"] is False and r.json()["days"] == []
    assert (await c.delete(url, headers=coach)).status_code == 204
    assert (await c.get("/api/v1/programs/?scope=mine", headers=coach)).json() == []


@pytest.mark.asyncio
async def test_bad_video_link_rejected(strict_client: AsyncClient):
    c = strict_client
    coach, _ = await user(c, "pg_c4", coach=True)
    url = await program(c, coach, publish=False)
    bad = {"exercises": [{"name": "x", "video_url": "javascript:alert(1)"}]}
    assert (await c.put(f"{url}/days/1/2", json=bad, headers=coach)).status_code == 422
