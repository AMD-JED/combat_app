"""v12: group sessions, GET /open-mats, gym is_member / filters."""
from datetime import datetime, timedelta, timezone

import pytest
from httpx import AsyncClient


async def register_and_login(client: AsyncClient, email: str, username: str) -> str:
    await client.post("/api/v1/auth/register", json={
        "email": email, "username": username, "full_name": f"Fighter {username}",
        "password": "testpass123", "password_confirm": "testpass123",
    })
    resp = await client.post("/api/v1/auth/login", data={"username": email, "password": "testpass123"})
    return resp.json()["access_token"]


def auth(token: str) -> dict:
    return {"Authorization": f"Bearer {token}"}


async def create_gym(client, token, name="Iron Gym", sports=("combat",), location="Paris"):
    resp = await client.post(
        "/api/v1/gyms/",
        json={"name": name, "location": location, "sports": list(sports)},
        headers=auth(token),
    )
    assert resp.status_code == 201, resp.text
    return resp.json()


def in_hours(h: int) -> str:
    return (datetime.now(timezone.utc) + timedelta(hours=h)).isoformat()


async def create_session(client, token, gym_id, **overrides):
    body = {"title": "Sparring Hard", "starts_at": in_hours(24), "capacity": 2,
            "category": "Sparring", "intensity": "intense", "price_cents": 1500}
    body.update(overrides)
    return await client.post(f"/api/v1/gyms/{gym_id}/sessions", json=body, headers=auth(token))


@pytest.mark.asyncio
async def test_only_owner_creates_session_and_coach_defaults_to_owner(client: AsyncClient):
    owner = await register_and_login(client, "gs_o1@test.com", "gs_o1")
    other = await register_and_login(client, "gs_x1@test.com", "gs_x1")
    gym = await create_gym(client, owner)

    assert (await create_session(client, other, gym["id"])).status_code == 403
    resp = await create_session(client, owner, gym["id"])
    assert resp.status_code == 201, resp.text
    body = resp.json()
    assert body["coach_username"] == "gs_o1"
    assert body["capacity"] == 2 and body["slots_left"] == 2 and body["enrolled_count"] == 0
    assert body["gym_name"] == "Iron Gym" and body["location"] == "Paris"
    assert body["is_enrolled_by_me"] is False


@pytest.mark.asyncio
async def test_session_validation(client: AsyncClient):
    owner = await register_and_login(client, "gs_o2@test.com", "gs_o2")
    outsider = await register_and_login(client, "gs_x2@test.com", "gs_x2")
    gym = await create_gym(client, owner)

    past = await create_session(client, owner, gym["id"], starts_at=in_hours(-3))
    assert past.status_code == 400
    bad_intensity = await create_session(client, owner, gym["id"], intensity="insane")
    assert bad_intensity.status_code == 422
    zero_cap = await create_session(client, owner, gym["id"], capacity=0)
    assert zero_cap.status_code == 422
    me = (await client.get("/api/v1/auth/me", headers=auth(outsider))).json()
    not_member_coach = await create_session(client, owner, gym["id"], coach_id=me["id"])
    assert not_member_coach.status_code == 400


@pytest.mark.asyncio
async def test_join_leave_full_and_duplicate(client: AsyncClient):
    owner = await register_and_login(client, "gs_o3@test.com", "gs_o3")
    a = await register_and_login(client, "gs_a3@test.com", "gs_a3")
    b = await register_and_login(client, "gs_b3@test.com", "gs_b3")
    c = await register_and_login(client, "gs_c3@test.com", "gs_c3")
    gym = await create_gym(client, owner)
    sid = (await create_session(client, owner, gym["id"], capacity=2)).json()["id"]

    r = await client.post(f"/api/v1/group-sessions/{sid}/join", headers=auth(a))
    assert r.status_code == 201
    assert r.json()["is_enrolled_by_me"] is True and r.json()["slots_left"] == 1
    assert (await client.post(f"/api/v1/group-sessions/{sid}/join", headers=auth(a))).status_code == 400
    assert (await client.post(f"/api/v1/group-sessions/{sid}/join", headers=auth(b))).status_code == 201
    full = await client.post(f"/api/v1/group-sessions/{sid}/join", headers=auth(c))
    assert full.status_code == 409

    assert (await client.delete(f"/api/v1/group-sessions/{sid}/join", headers=auth(a))).status_code == 204
    assert (await client.delete(f"/api/v1/group-sessions/{sid}/join", headers=auth(a))).status_code == 400
    assert (await client.post(f"/api/v1/group-sessions/{sid}/join", headers=auth(c))).status_code == 201


@pytest.mark.asyncio
async def test_list_upcoming_filters_and_personalisation(client: AsyncClient):
    owner = await register_and_login(client, "gs_o4@test.com", "gs_o4")
    me = await register_and_login(client, "gs_m4@test.com", "gs_m4")
    combat = await create_gym(client, owner, "Combat Club", ["combat"])
    run = await create_gym(client, owner, "Run Club", ["running"], "Lyon")
    s1 = (await create_session(client, owner, combat["id"], title="Late", starts_at=in_hours(48))).json()
    s2 = (await create_session(client, owner, combat["id"], title="Soon", starts_at=in_hours(5))).json()
    await create_session(client, owner, run["id"], title="Long run", starts_at=in_hours(10))
    await client.post(f"/api/v1/group-sessions/{s2['id']}/join", headers=auth(me))

    everything = (await client.get("/api/v1/group-sessions/")).json()
    assert [s["title"] for s in everything] == ["Soon", "Long run", "Late"]
    assert all(s["is_enrolled_by_me"] is False for s in everything)  # anonymous

    mine = (await client.get("/api/v1/group-sessions/", headers=auth(me))).json()
    assert [s["is_enrolled_by_me"] for s in mine] == [True, False, False]

    only_combat = (await client.get("/api/v1/group-sessions/?sport=combat")).json()
    assert [s["title"] for s in only_combat] == ["Soon", "Late"]
    by_text = (await client.get("/api/v1/group-sessions/?q=run")).json()
    assert [s["title"] for s in by_text] == ["Long run"]
    by_gym = (await client.get(f"/api/v1/gyms/{combat['id']}/sessions")).json()
    assert {s["id"] for s in by_gym} == {s1["id"], s2["id"]}
    assert (await client.get(f"/api/v1/group-sessions/{s1['id']}")).status_code == 200
    assert (await client.get("/api/v1/group-sessions/9999")).status_code == 404


@pytest.mark.asyncio
async def test_delete_session_owner_only_and_cascades(client: AsyncClient):
    owner = await register_and_login(client, "gs_o5@test.com", "gs_o5")
    other = await register_and_login(client, "gs_x5@test.com", "gs_x5")
    gym = await create_gym(client, owner)
    sid = (await create_session(client, owner, gym["id"])).json()["id"]
    await client.post(f"/api/v1/group-sessions/{sid}/join", headers=auth(other))

    assert (await client.delete(f"/api/v1/group-sessions/{sid}", headers=auth(other))).status_code == 403
    assert (await client.delete(f"/api/v1/group-sessions/{sid}", headers=auth(owner))).status_code == 204
    assert (await client.get(f"/api/v1/group-sessions/{sid}")).status_code == 404


@pytest.mark.asyncio
async def test_list_open_mats_upcoming_sport_rsvp(client: AsyncClient):
    owner = await register_and_login(client, "gs_o6@test.com", "gs_o6")
    me = await register_and_login(client, "gs_m6@test.com", "gs_m6")
    combat = await create_gym(client, owner, "Combat Club", ["combat"])
    run = await create_gym(client, owner, "Run Club", ["running"])

    async def mat(gym_id, **body):
        r = await client.post(f"/api/v1/gyms/{gym_id}/open-mats", json=body, headers=auth(owner))
        assert r.status_code == 201, r.text
        return r.json()

    soon = await mat(combat["id"], title="Soon mat", is_recurring=False, event_datetime=in_hours(6))
    await mat(combat["id"], title="Old mat", is_recurring=False, event_datetime=in_hours(-6))
    await mat(combat["id"], title="Weekly rolls", is_recurring=True, recurrence_day="saturday", start_time="10:00:00")
    await mat(run["id"], title="Track night", is_recurring=False, event_datetime=in_hours(12))

    titles = [m["title"] for m in (await client.get("/api/v1/open-mats/")).json()]
    assert "Old mat" not in titles
    assert set(titles) == {"Soon mat", "Weekly rolls", "Track night"}
    assert titles[0] == "Soon mat" or titles[0] == "Weekly rolls"  # soonest first, whichever comes next

    combat_only = {m["title"] for m in (await client.get("/api/v1/open-mats/?sport=combat")).json()}
    assert combat_only == {"Soon mat", "Weekly rolls"}
    assert [m["title"] for m in (await client.get("/api/v1/open-mats/?q=track")).json()] == ["Track night"]
    assert len((await client.get("/api/v1/open-mats/?limit=1")).json()) == 1

    await client.post(f"/api/v1/open-mats/{soon['id']}/rsvp", headers=auth(me))
    mine = {m["title"]: m for m in (await client.get("/api/v1/open-mats/", headers=auth(me))).json()}
    assert mine["Soon mat"]["is_rsvped_by_me"] is True and mine["Soon mat"]["rsvp_count"] == 1
    assert mine["Weekly rolls"]["is_rsvped_by_me"] is False
    # an invalid token is treated as anonymous, not a 401
    bad = await client.get("/api/v1/open-mats/", headers={"Authorization": "Bearer nope"})
    assert bad.status_code == 200

    # the per-gym list now reflects the caller's RSVP too
    per_gym = (await client.get(f"/api/v1/gyms/{combat['id']}/open-mats", headers=auth(me))).json()
    assert {m["title"]: m["is_rsvped_by_me"] for m in per_gym}["Soon mat"] is True


@pytest.mark.asyncio
async def test_gym_is_member_and_list_filters(client: AsyncClient):
    owner = await register_and_login(client, "gs_o7@test.com", "gs_o7")
    me = await register_and_login(client, "gs_m7@test.com", "gs_m7")
    g1 = await create_gym(client, owner, "Alpha Boxing", ["combat"], "Paris")
    await create_gym(client, owner, "Beta Runners", ["running"], "Lyon")

    assert (await client.get(f"/api/v1/gyms/{g1['id']}")).json()["is_member"] is False
    assert (await client.get(f"/api/v1/gyms/{g1['id']}", headers=auth(owner))).json()["is_member"] is True
    assert (await client.get(f"/api/v1/gyms/{g1['id']}", headers=auth(me))).json()["is_member"] is False
    await client.post(f"/api/v1/gyms/{g1['id']}/join", headers=auth(me))
    assert (await client.get(f"/api/v1/gyms/{g1['id']}", headers=auth(me))).json()["is_member"] is True

    assert [g["name"] for g in (await client.get("/api/v1/gyms/?sport=running")).json()] == ["Beta Runners"]
    assert [g["name"] for g in (await client.get("/api/v1/gyms/?q=paris")).json()] == ["Alpha Boxing"]
    listed = (await client.get("/api/v1/gyms/", headers=auth(me))).json()
    assert {g["name"]: g["is_member"] for g in listed} == {"Alpha Boxing": True, "Beta Runners": False}


@pytest.mark.asyncio
async def test_delete_open_mat_owner_only_and_cascades_rsvps(client: AsyncClient):
    owner = await register_and_login(client, "gs_o7@test.com", "gs_o7")
    other = await register_and_login(client, "gs_x7@test.com", "gs_x7")
    gym = await create_gym(client, owner)
    created = await client.post(
        f"/api/v1/gyms/{gym['id']}/open-mats",
        json={"title": "Sunday rolls", "is_recurring": False, "event_datetime": in_hours(24)},
        headers=auth(owner),
    )
    assert created.status_code == 201, created.text
    mat_id = created.json()["id"]
    assert (await client.post(f"/api/v1/open-mats/{mat_id}/rsvp", headers=auth(other))).status_code == 201

    assert (await client.delete(f"/api/v1/open-mats/{mat_id}")).status_code in (401, 403)
    assert (await client.delete(f"/api/v1/open-mats/{mat_id}", headers=auth(other))).status_code == 403
    assert (await client.delete("/api/v1/open-mats/99999", headers=auth(owner))).status_code == 404
    assert (await client.delete(f"/api/v1/open-mats/{mat_id}", headers=auth(owner))).status_code == 204
    assert (await client.get(f"/api/v1/open-mats/{mat_id}")).status_code == 404
    assert (await client.get(f"/api/v1/gyms/{gym['id']}/open-mats")).json() == []
