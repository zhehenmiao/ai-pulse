import json

import pytest
import yaml
from fastapi.testclient import TestClient
from jsonschema import Draft202012Validator

from app.config import API_CONTRACT, SEED_FILE, Settings
from app.main import create_app


@pytest.fixture(scope="session")
def seed():
    return json.loads(SEED_FILE.read_text(encoding="utf-8"))


@pytest.fixture
def settings(tmp_path):
    return Settings(
        database_url=f"sqlite:///{(tmp_path / 'aipulse.db').as_posix()}",
        jwt_secret="",
        llm_api_key="",
        llm_base_url="https://provider.example/v1",
        llm_model="test-model",
        learning_timezone="Asia/Shanghai",
    )


@pytest.fixture
def client(settings):
    with TestClient(create_app(settings)) as test_client:
        yield test_client


def auth_headers(access_token):
    return {"Authorization": f"Bearer {access_token}"}


@pytest.fixture
def guest(client):
    response = client.post("/api/v1/auth/guest", json={"device_id": "test-device"})
    response.raise_for_status()
    return response.json()


@pytest.fixture
def headers(guest):
    return auth_headers(guest["access_token"])


def contract_schema(value):
    if isinstance(value, list):
        return [contract_schema(item) for item in value]
    if not isinstance(value, dict):
        return value
    schema = {key: contract_schema(item) for key, item in value.items() if key != "nullable"}
    if value.get("nullable") and "type" in schema:
        schema["type"] = [schema["type"], "null"]
    if "properties" in schema:
        # Also detect accidental additions to the wire format.
        schema["additionalProperties"] = False
    return schema


@pytest.fixture(scope="session")
def assert_contract():
    contract = yaml.safe_load(API_CONTRACT.read_text(encoding="utf-8"))
    components = contract_schema(contract["components"])

    def validate(response, path, method="get", status=200):
        assert response.status_code == status, response.text
        if status == 200:
            schema = contract["paths"][path][method]["responses"]["200"]["content"]["application/json"]["schema"]
        else:
            schema = {"$ref": "#/components/schemas/ErrorResponse"}
        payload = response.json()
        Draft202012Validator(
            {**contract_schema(schema), "components": components},
            format_checker=Draft202012Validator.FORMAT_CHECKER,
        ).validate(payload)
        return payload

    return validate
