"""Gemini 呼び出しの共通処理の単体テスト。"""

from unittest.mock import MagicMock

import pytest
from google.genai import errors

import gemini_client
from gemini_client import CallBudget, GeminiError, QuotaExceeded, generate_json


def fake_client(texts=None, error=None):
    client = MagicMock()
    if error is not None:
        client.models.generate_content.side_effect = error
    else:
        client.models.generate_content.side_effect = [MagicMock(text=t) for t in texts]
    return client


def api_error(code):
    return errors.APIError(code, {"error": {"message": "失敗", "status": "ERROR"}})


def test_model_name_is_current():
    assert gemini_client.MODEL_NAME == "gemini-3.5-flash-lite"


def test_generate_json_raises_quota_without_retry():
    client = fake_client(error=api_error(429))
    with pytest.raises(QuotaExceeded):
        generate_json(client, "p", None, wait_s=0)
    assert client.models.generate_content.call_count == 1


def test_generate_json_retries_broken_json_then_succeeds():
    client = fake_client(texts=["{broken", '{"a": 1}'])
    assert generate_json(client, "p", None, wait_s=0) == {"a": 1}


def test_generate_json_raises_gemini_error_after_all_attempts():
    client = fake_client(error=api_error(503))
    with pytest.raises(GeminiError):
        generate_json(client, "p", None, attempts=3, wait_s=0)
    assert client.models.generate_content.call_count == 3


def test_generate_json_sends_model_timeout_and_no_temperature():
    client = fake_client(texts=["{}"])
    generate_json(client, "p", None, timeout_s=7)
    kwargs = client.models.generate_content.call_args.kwargs
    assert kwargs["model"] == gemini_client.MODEL_NAME
    assert kwargs["config"].temperature is None
    assert kwargs["config"].response_mime_type == "application/json"
    assert kwargs["config"].http_options.timeout == 7000


def test_budget_stops_before_calling():
    client = fake_client(texts=["{}"])
    with pytest.raises(QuotaExceeded):
        generate_json(client, "p", None, budget=CallBudget(0))
    assert client.models.generate_content.call_count == 0


def test_budget_counts_retries():
    client = fake_client(texts=["{broken", "{broken", "{}"])
    budget = CallBudget(2)
    with pytest.raises(QuotaExceeded):
        generate_json(client, "p", None, budget=budget, attempts=3, wait_s=0)
    assert client.models.generate_content.call_count == 2
    assert budget.used == 2
