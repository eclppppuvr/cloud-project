"""Yandex Cloud Function: статистика текста (число слов и символов).

Вызывается приложением по HTTPS с IAM-токеном сервисного аккаунта ВМ.
Тело запроса: {"text": "..."}. Ответ: {"words": N, "chars": M}.
"""
import base64
import json


def _response(status, payload):
    return {
        "statusCode": status,
        "headers": {"Content-Type": "application/json; charset=utf-8"},
        "body": json.dumps(payload, ensure_ascii=False),
    }


def handler(event, context):
    raw = event.get("body") or "{}"
    if event.get("isBase64Encoded"):
        raw = base64.b64decode(raw).decode("utf-8")
    try:
        payload = json.loads(raw)
    except ValueError:
        return _response(400, {"error": "ожидается JSON"})

    text = payload.get("text") if isinstance(payload, dict) else None
    if not isinstance(text, str):
        return _response(400, {"error": "поле text должно быть строкой"})

    return _response(200, {"words": len(text.split()), "chars": len(text)})
