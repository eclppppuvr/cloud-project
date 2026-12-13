import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "function"))

from index import handler  # noqa: E402


def call(body):
    return handler({"body": body}, None)


def test_counts_words_and_chars():
    response = call(json.dumps({"text": "раз два три"}))
    assert response["statusCode"] == 200
    assert json.loads(response["body"]) == {"words": 3, "chars": 11}


def test_empty_text():
    assert json.loads(call(json.dumps({"text": ""}))["body"]) == {"words": 0, "chars": 0}


def test_bad_requests():
    assert call("not json")["statusCode"] == 400
    assert call(json.dumps({"text": 5}))["statusCode"] == 400
    assert call(json.dumps([1]))["statusCode"] == 400
