from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timedelta, timezone

import jwt
from sqlalchemy import select

from app.models import User
from conftest import auth_headers


def test_guest_with_and_without_device(client, assert_contract):
    path = "/api/v1/auth/guest"
    anonymous = assert_contract(client.post(path), path, "post")
    another = assert_contract(client.post(path, json={"nickname": "访客甲"}), path, "post")
    assert anonymous["user"]["id"] != another["user"]["id"]
    assert another["user"]["nickname"] == "访客甲"
    assert anonymous["user"]["is_guest"]
    assert anonymous["user"]["email"] is None

    device = assert_contract(client.post(path, json={"device_id": "device-1", "nickname": None}), path, "post")
    again = assert_contract(client.post(path, json={"device_id": "device-1"}), path, "post")
    assert device["access_token"] != again["access_token"]
    assert device["user"] == again["user"]


def test_guest_upgrade_keeps_progress_and_requires_password(client, guest, headers, assert_contract):
    client.post("/api/v1/lessons/lesson-transformer-flash/complete", headers=headers).raise_for_status()
    client.post("/api/v1/glossary/term-transformer/master", headers=headers).raise_for_status()
    path = "/api/v1/auth/register"
    payload = {"email": "Learner@example.com", "password": "test-pass-123", "nickname": "学习者"}
    upgraded = assert_contract(client.post(path, json={
        **payload, "upgrade_guest_token": guest["access_token"],
    }), path, "post")
    user = upgraded["user"]
    assert user["id"] == guest["user"]["id"]
    assert not user["is_guest"]
    assert user["email"] == "learner@example.com"
    assert user["xp"] == 20
    assert client.get("/api/v1/me/summary", headers=headers).status_code == 401
    new_guest = client.post("/api/v1/auth/guest", json={"device_id": "test-device"}).json()
    assert new_guest["user"]["id"] != user["id"]

    login_path = "/api/v1/auth/login"
    login = assert_contract(client.post(login_path, json=payload), login_path, "post")
    summary = client.get("/api/v1/me/summary", headers=auth_headers(login["access_token"])).json()
    assert summary["user"] == user
    assert summary["mastered_terms_count"] == 1
    assert_contract(client.post(path, json=payload), path, "post", 409)
    assert_contract(client.post(login_path, json={**payload, "password": "invalid"}), login_path, "post", 401)
    with client.app.state.sessions() as db:
        account = db.scalar(select(User).where(User.email == user["email"]))
        assert account.password_hash.startswith("pbkdf2_sha256$")
        assert payload["password"] not in account.password_hash


def test_direct_registration_and_token_validation(client, assert_contract):
    path = "/api/v1/auth/register"
    payload = {"email": "direct@example.com", "password": "test-password", "nickname": "Direct"}
    response = client.post(path, json={**payload, "password": "12345"})
    assert_contract(response, path, "post", 422)
    assert "12345" not in response.text
    assert_contract(client.post(path, json={**payload, "upgrade_guest_token": "invalid"}), path, "post", 401)
    created = assert_contract(client.post(path, json=payload), path, "post")
    key = client.app.state.signing_key
    claims = jwt.decode(created["access_token"], key, algorithms=["HS256"], issuer="ai-pulse")
    expired = jwt.encode({**claims, "exp": datetime.now(timezone.utc) - timedelta(seconds=1)}, key, algorithm="HS256")
    assert client.get("/api/v1/tracks", headers=auth_headers(expired)).status_code == 401
    assert client.get("/api/v1/tracks", headers=auth_headers(created["access_token"])).status_code == 200


def test_concurrent_guest_reuse(client):
    with ThreadPoolExecutor(max_workers=4) as pool:
        responses = list(pool.map(lambda _: client.post("/api/v1/auth/guest", json={"device_id": "same"}), range(4)))
    assert {response.status_code for response in responses} == {200}
    assert len({response.json()["user"]["id"] for response in responses}) == 1
