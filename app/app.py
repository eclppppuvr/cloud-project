"""Приложение «Заметки»: CRUD по HTTP (HTML-страница + JSON API).

Конфигурация только через переменные окружения (см. README):
  YDB_ENDPOINT, YDB_DATABASE  — подключение к YDB Serverless (если не заданы — SQLite)
  YDB_ACCESS_TOKEN            — необязательно, для локального запуска с YDB
  STATIC_BASE_URL             — адрес статики в Object Storage (если не задан — /static)
  FUNCTION_URL                — адрес Cloud Function для подсчёта статистики текста
  SQLITE_PATH                 — файл SQLite для локального режима
"""
import os
import socket
import threading

import requests
from flask import Flask, jsonify, render_template, request, url_for
from werkzeug.exceptions import BadRequest, HTTPException, NotFound

from store import SqliteStore, YdbStore

TITLE_MAX = 200
BODY_MAX = 5000
METADATA_TOKEN_URL = (
    "http://169.254.169.254/computeMetadata/v1/instance/service-accounts/default/token"
)


def build_store_from_env():
    endpoint = os.environ.get("YDB_ENDPOINT")
    database = os.environ.get("YDB_DATABASE")
    if endpoint and database:
        return YdbStore(endpoint, database, os.environ.get("YDB_ACCESS_TOKEN"))
    return SqliteStore(os.environ.get("SQLITE_PATH", "notes.db"))


def analyze(text, logger):
    """Статистика текста: сначала Cloud Function, при недоступности — локальный подсчёт."""
    url = os.environ.get("FUNCTION_URL")
    if url:
        try:
            token = requests.get(
                METADATA_TOKEN_URL, headers={"Metadata-Flavor": "Google"}, timeout=2
            ).json()["access_token"]
            response = requests.post(
                url,
                json={"text": text},
                headers={"Authorization": f"Bearer {token}"},
                timeout=5,
            )
            response.raise_for_status()
            data = response.json()
            return int(data["words"]), int(data["chars"])
        except Exception:
            logger.warning("Cloud Function недоступна, считаю локально", exc_info=True)
    return len(text.split()), len(text)


def validate(payload):
    if not isinstance(payload, dict):
        raise BadRequest("ожидается JSON-объект")
    title = payload.get("title")
    body = payload.get("body", "")
    if not isinstance(title, str) or not isinstance(body, str):
        raise BadRequest("title и body должны быть строками")
    title, body = title.strip(), body.strip()
    if not title:
        raise BadRequest("title обязателен")
    if len(title) > TITLE_MAX:
        raise BadRequest(f"title не длиннее {TITLE_MAX} символов")
    if len(body) > BODY_MAX:
        raise BadRequest(f"body не длиннее {BODY_MAX} символов")
    return title, body


def create_app(store=None):
    app = Flask(__name__)
    state = {"store": store}
    lock = threading.Lock()
    static_base = os.environ.get("STATIC_BASE_URL", "").rstrip("/")

    def get_store():
        # Подключение создаётся при первом обращении, а не при импорте модуля:
        # так gunicorn стартует даже если YDB временно недоступна.
        if state["store"] is None:
            with lock:
                if state["store"] is None:
                    state["store"] = build_store_from_env()
        return state["store"]

    @app.context_processor
    def template_helpers():
        def static_url(name):
            if static_base:
                return f"{static_base}/{name}"
            return url_for("static", filename=name)

        return {"static_url": static_url, "hostname": socket.gethostname()}

    @app.errorhandler(HTTPException)
    def http_error(error):
        return jsonify(error=error.description), error.code

    @app.errorhandler(Exception)
    def unexpected_error(error):
        app.logger.exception("необработанная ошибка")
        return jsonify(error="внутренняя ошибка сервера"), 500

    @app.get("/")
    def index():
        return render_template("index.html")

    @app.get("/health")
    @app.get("/api/health")
    def health():
        # На ВМ /health отдаёт Nginx (статика), а /api/health доходит до приложения:
        # именно его удобно использовать для проверок балансировщика на этапе 3.
        return jsonify(status="ok", instance=socket.gethostname())

    if os.environ.get("ENABLE_TEST_ERROR") == "1":
        # Только для проверки мониторинга: настоящая ошибка 500 через балансировщик.
        # Включается переменной enable_test_endpoint в Terraform, по умолчанию выключен.
        @app.get("/api/test-error")
        def test_error():
            raise RuntimeError("тестовая ошибка для проверки мониторинга")

    @app.get("/api/notes")
    def list_notes():
        return jsonify(get_store().list())

    @app.post("/api/notes")
    def create_note():
        title, body = validate(request.get_json(silent=True))
        words, chars = analyze(body, app.logger)
        note = get_store().create(title, body, words, chars)
        return jsonify(note), 201

    @app.get("/api/notes/<note_id>")
    def read_note(note_id):
        note = get_store().get(note_id)
        if note is None:
            raise NotFound("заметка не найдена")
        return jsonify(note)

    @app.put("/api/notes/<note_id>")
    def update_note(note_id):
        title, body = validate(request.get_json(silent=True))
        words, chars = analyze(body, app.logger)
        note = get_store().update(note_id, title, body, words, chars)
        if note is None:
            raise NotFound("заметка не найдена")
        return jsonify(note)

    @app.delete("/api/notes/<note_id>")
    def delete_note(note_id):
        if not get_store().delete(note_id):
            raise NotFound("заметка не найдена")
        return "", 204

    return app


app = create_app()

if __name__ == "__main__":
    app.run(host="0.0.0.0", port=int(os.environ.get("PORT", "8080")))
