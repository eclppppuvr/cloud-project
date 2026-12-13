import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app import create_app  # noqa: E402
from store import SqliteStore  # noqa: E402


@pytest.fixture()
def client():
    app = create_app(SqliteStore())
    app.testing = True
    return app.test_client()


@pytest.mark.parametrize("path", ["/health", "/api/health"])
def test_health(client, path):
    response = client.get(path)
    assert response.status_code == 200
    assert response.get_json()["status"] == "ok"


def test_index_page(client):
    response = client.get("/")
    assert response.status_code == 200
    assert "Заметки".encode() in response.data


def test_full_crud_cycle(client):
    # Create
    created = client.post("/api/notes", json={"title": "Первая", "body": "раз два три"})
    assert created.status_code == 201
    note = created.get_json()
    assert note["words"] == 3
    assert note["chars"] == len("раз два три")

    # Read
    assert client.get(f"/api/notes/{note['id']}").get_json()["title"] == "Первая"
    assert [n["id"] for n in client.get("/api/notes").get_json()] == [note["id"]]

    # Update (одно поле)
    updated = client.put(
        f"/api/notes/{note['id']}", json={"title": "Изменённая", "body": "раз два три"}
    )
    assert updated.status_code == 200
    assert client.get(f"/api/notes/{note['id']}").get_json()["title"] == "Изменённая"

    # Delete
    assert client.delete(f"/api/notes/{note['id']}").status_code == 204
    assert client.get(f"/api/notes/{note['id']}").status_code == 404
    assert client.get("/api/notes").get_json() == []


@pytest.mark.parametrize(
    "payload",
    [{}, {"title": ""}, {"title": "   "}, {"title": 5}, {"title": "x" * 201}, {"title": "a", "body": "x" * 5001}],
)
def test_validation(client, payload):
    assert client.post("/api/notes", json=payload).status_code == 400


def test_not_json(client):
    assert client.post("/api/notes", data="не json").status_code == 400


def test_missing_note(client):
    assert client.get("/api/notes/nope").status_code == 404
    assert client.put("/api/notes/nope", json={"title": "a"}).status_code == 404
    assert client.delete("/api/notes/nope").status_code == 404


def test_test_error_endpoint_disabled_by_default(client):
    assert client.get("/api/test-error").status_code == 404


def test_test_error_endpoint_returns_500_when_enabled(monkeypatch):
    monkeypatch.setenv("ENABLE_TEST_ERROR", "1")
    app = create_app(SqliteStore())
    app.testing = False  # чтобы сработал обработчик ошибок, а не проброс исключения
    response = app.test_client().get("/api/test-error")
    assert response.status_code == 500
    assert response.get_json()["error"]
