import pytest
import yaml
from fastapi.openapi.utils import get_openapi

from app.config import API_CONTRACT

PROTECTED_ROUTES = [
    ("get", "/me/summary"),
    ("get", "/tracks"),
    ("get", "/lessons/lesson-transformer-flash"),
    ("post", "/lessons/lesson-transformer-flash/complete"),
    ("get", "/lessons/lesson-transformer-flash/quiz"),
    ("get", "/quizzes/daily-sprint"),
    ("post", "/quizzes/check"),
    ("post", "/quizzes/submit"),
    ("get", "/glossary"),
    ("post", "/glossary/term-transformer/master"),
    ("get", "/mistakes"),
    ("get", "/tutor/suggestions"),
    ("post", "/tutor/chat"),
]


def test_openapi_and_mounted_routes(client):
    contract = yaml.safe_load(API_CONTRACT.read_text(encoding="utf-8"))
    assert client.get("/openapi.json").json() == contract
    mounted = get_openapi(title=client.app.title, version=client.app.version, routes=client.app.routes)
    assert set(mounted["paths"]) == set(contract["paths"])
    for path, methods in contract["paths"].items():
        for method, expected in methods.items():
            actual = mounted["paths"][path][method]
            assert actual.get("security", []) == expected.get("security", [])
            assert {(p["name"], p["in"], p["required"]) for p in actual.get("parameters", [])} == {
                (p["name"], p["in"], p.get("required", False)) for p in expected.get("parameters", [])
            }
            assert actual.get("requestBody", {}).get("required", False) == (
                expected.get("requestBody", {}).get("required", False)
            )


@pytest.mark.parametrize("method,path", PROTECTED_ROUTES)
def test_protected_routes_require_bearer(client, assert_contract, method, path):
    response = client.request(method, "/api/v1" + path)
    error = assert_contract(response, path, method, 401)["error"]
    assert error["code"] == "UNAUTHORIZED"
    assert response.headers["www-authenticate"] == "Bearer"


def test_health_and_cors(client, assert_contract):
    path = "/api/v1/health"
    data = assert_contract(client.get(path), path)
    assert data == {
        "status": "ok", "database": "connected", "tutor_mode": "fallback", "llm_model": None, "version": "2.0.0"
    }
    preflight = client.options("/api/v1/quizzes/check", headers={
        "Origin": "http://localhost:8081",
        "Access-Control-Request-Method": "POST",
        "Access-Control-Request-Headers": "authorization,content-type",
    })
    assert preflight.status_code == 200
    assert preflight.headers["access-control-allow-origin"] == "*"
    assert "authorization" in preflight.headers["access-control-allow-headers"]


def test_uniform_validation_and_routing_errors(client, headers, assert_contract):
    response = client.post("/api/v1/tutor/chat", headers=headers, json={"persona": "admin", "message": "x"})
    assert assert_contract(response, "/api/v1/tutor/chat", "post", 422)["error"]["code"] == "VALIDATION_ERROR"
    for method, url, status in [("get", "/bad-url", 404), ("put", "/api/v1/health", 405)]:
        assert_contract(client.request(method, url), url, method, status)
