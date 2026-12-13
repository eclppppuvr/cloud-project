"""Хранилище заметок.

* YdbStore    — Yandex Database (Serverless), основной режим в облаке.
* SqliteStore — локальная разработка и автотесты, облако не нужно.

Оба класса имеют одинаковый интерфейс: list / get / create / update / delete.
Даты хранятся строками ISO 8601 (UTC), чтобы не зависеть от типов даты в разных СУБД.
"""
import sqlite3
import threading
import uuid
from datetime import datetime, timezone

COLUMNS = ("id", "title", "body", "words", "chars", "created_at", "updated_at")


def utc_now():
    return datetime.now(timezone.utc).isoformat(timespec="seconds")


class SqliteStore:
    def __init__(self, path=":memory:"):
        self._lock = threading.Lock()
        self._db = sqlite3.connect(path, check_same_thread=False)
        self._db.row_factory = sqlite3.Row
        with self._lock, self._db:
            self._db.execute(
                """CREATE TABLE IF NOT EXISTS notes (
                    id TEXT PRIMARY KEY,
                    title TEXT NOT NULL,
                    body TEXT NOT NULL,
                    words INTEGER NOT NULL,
                    chars INTEGER NOT NULL,
                    created_at TEXT NOT NULL,
                    updated_at TEXT NOT NULL
                )"""
            )

    def list(self):
        with self._lock:
            rows = self._db.execute(
                "SELECT * FROM notes ORDER BY created_at DESC, id"
            ).fetchall()
        return [dict(r) for r in rows]

    def get(self, note_id):
        with self._lock:
            row = self._db.execute(
                "SELECT * FROM notes WHERE id = ?", (note_id,)
            ).fetchone()
        return dict(row) if row else None

    def create(self, title, body, words, chars):
        now = utc_now()
        note = {
            "id": str(uuid.uuid4()),
            "title": title,
            "body": body,
            "words": words,
            "chars": chars,
            "created_at": now,
            "updated_at": now,
        }
        with self._lock, self._db:
            self._db.execute(
                "INSERT INTO notes (id, title, body, words, chars, created_at, updated_at)"
                " VALUES (:id, :title, :body, :words, :chars, :created_at, :updated_at)",
                note,
            )
        return note

    def update(self, note_id, title, body, words, chars):
        with self._lock, self._db:
            cur = self._db.execute(
                "UPDATE notes SET title = ?, body = ?, words = ?, chars = ?, updated_at = ?"
                " WHERE id = ?",
                (title, body, words, chars, utc_now(), note_id),
            )
        if cur.rowcount == 0:
            return None
        return self.get(note_id)

    def delete(self, note_id):
        with self._lock, self._db:
            cur = self._db.execute("DELETE FROM notes WHERE id = ?", (note_id,))
        return cur.rowcount > 0


SCHEMA = """
CREATE TABLE IF NOT EXISTS notes (
    id Utf8 NOT NULL,
    title Utf8 NOT NULL,
    body Utf8 NOT NULL,
    words Int64 NOT NULL,
    chars Int64 NOT NULL,
    created_at Utf8 NOT NULL,
    updated_at Utf8 NOT NULL,
    PRIMARY KEY (id)
);
"""

SELECT_COLUMNS = "id, title, body, words, chars, created_at, updated_at"


class YdbStore:
    """Yandex Database Serverless через Query Service (пул сессий с повторами)."""

    def __init__(self, endpoint, database, access_token=None):
        import ydb

        self._ydb = ydb
        # В облаке токен берётся у сервиса метаданных ВМ (сервисный аккаунт ВМ).
        # Локально можно передать IAM-токен: yc iam create-token.
        if access_token:
            credentials = ydb.AccessTokenCredentials(access_token)
        else:
            credentials = ydb.iam.MetadataUrlCredentials()
        self._driver = ydb.Driver(
            endpoint=endpoint, database=database, credentials=credentials
        )
        self._driver.wait(timeout=15, fail_fast=True)
        self._pool = ydb.QuerySessionPool(self._driver)
        self._pool.execute_with_retries(SCHEMA)

    def _run(self, query, params=None):
        return self._pool.execute_with_retries(query, params or {})

    @staticmethod
    def _to_dict(row):
        return {column: row[column] for column in COLUMNS}

    def list(self):
        result = self._run(
            f"SELECT {SELECT_COLUMNS} FROM notes ORDER BY created_at DESC, id;"
        )
        return [self._to_dict(row) for row in result[0].rows]

    def get(self, note_id):
        T = self._ydb.PrimitiveType
        result = self._run(
            f"SELECT {SELECT_COLUMNS} FROM notes WHERE id = $id;",
            {"$id": (note_id, T.Utf8)},
        )
        rows = result[0].rows
        return self._to_dict(rows[0]) if rows else None

    def create(self, title, body, words, chars):
        T = self._ydb.PrimitiveType
        now = utc_now()
        note = {
            "id": str(uuid.uuid4()),
            "title": title,
            "body": body,
            "words": words,
            "chars": chars,
            "created_at": now,
            "updated_at": now,
        }
        self._run(
            "UPSERT INTO notes (id, title, body, words, chars, created_at, updated_at)"
            " VALUES ($id, $title, $body, $words, $chars, $created_at, $updated_at);",
            {
                "$id": (note["id"], T.Utf8),
                "$title": (title, T.Utf8),
                "$body": (body, T.Utf8),
                "$words": (words, T.Int64),
                "$chars": (chars, T.Int64),
                "$created_at": (now, T.Utf8),
                "$updated_at": (now, T.Utf8),
            },
        )
        return note

    def update(self, note_id, title, body, words, chars):
        if self.get(note_id) is None:
            return None
        T = self._ydb.PrimitiveType
        self._run(
            "UPDATE notes SET title = $title, body = $body, words = $words,"
            " chars = $chars, updated_at = $updated_at WHERE id = $id;",
            {
                "$id": (note_id, T.Utf8),
                "$title": (title, T.Utf8),
                "$body": (body, T.Utf8),
                "$words": (words, T.Int64),
                "$chars": (chars, T.Int64),
                "$updated_at": (utc_now(), T.Utf8),
            },
        )
        return self.get(note_id)

    def delete(self, note_id):
        if self.get(note_id) is None:
            return False
        T = self._ydb.PrimitiveType
        self._run("DELETE FROM notes WHERE id = $id;", {"$id": (note_id, T.Utf8)})
        return True
