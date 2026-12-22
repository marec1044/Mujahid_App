import json
from pathlib import Path

import pytest
from pydantic import ValidationError

from app.schemas.assistant import AnswerRequest, AnswerResponse


FIXTURES = Path(__file__).parent / "fixtures" / "assistant_answer_api"


@pytest.mark.parametrize(
    "name",
    [
        "answered",
        "no_results",
        "retrieval_unavailable",
        "insufficient_evidence",
        "conflicting_evidence",
        "clarification_required",
    ],
)
def test_response_contract_fixtures_validate(name: str) -> None:
    payload = json.loads((FIXTURES / f"{name}.json").read_text(encoding="utf-8"))
    answer = AnswerResponse.model_validate(payload)
    assert answer.answerStatus.value in {"answered", "abstained", "clarification_required"}


def test_request_contract_fixture_validates() -> None:
    payload = json.loads((FIXTURES / "answer_request.json").read_text(encoding="utf-8"))
    assert AnswerRequest.model_validate(payload).question == payload["question"]


def test_error_fixture_uses_stable_public_error_envelope() -> None:
    payload = json.loads((FIXTURES / "provider_timeout_error.json").read_text(encoding="utf-8"))
    assert payload == {
        "error": {
            "code": "provider_timeout",
            "message": "The answer provider timed out.",
            "details": [],
        }
    }


def test_answered_response_rejects_empty_segments_and_duplicate_references() -> None:
    base = json.loads((FIXTURES / "answered.json").read_text(encoding="utf-8"))
    base["segments"] = []
    with pytest.raises(ValidationError):
        AnswerResponse.model_validate(base)

    base = json.loads((FIXTURES / "answered.json").read_text(encoding="utf-8"))
    base["references"].append(dict(base["references"][0]))
    with pytest.raises(ValidationError):
        AnswerResponse.model_validate(base)


def test_answered_response_rejects_missing_or_unmapped_segment_evidence() -> None:
    payload = json.loads((FIXTURES / "answered.json").read_text(encoding="utf-8"))
    payload["segments"][0].pop("evidenceIds")
    with pytest.raises(ValidationError):
        AnswerResponse.model_validate(payload)

    payload = json.loads((FIXTURES / "answered.json").read_text(encoding="utf-8"))
    payload["segments"][0]["evidenceIds"] = ["unknown-passage"]
    with pytest.raises(ValidationError):
        AnswerResponse.model_validate(payload)
