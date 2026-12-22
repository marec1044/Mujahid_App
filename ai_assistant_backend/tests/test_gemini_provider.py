import asyncio
import logging

import pytest
from google.genai.errors import ClientError
from fastapi.testclient import TestClient
from contextlib import asynccontextmanager

from app.domain.answer import EvidenceAssessmentStatus, SegmentType, SourceStatus
from app.domain.provider import (
    InvalidProviderResponseError,
    ProviderInternalError,
    ProviderRateLimitError,
    ProviderRequestRejectedError,
    ProviderTimeoutError,
    ProviderUnavailableError,
)
from app.infrastructure.gemini_provider import GeminiProvider, _gemini_response_json_schema
import app.infrastructure.gemini_provider as gemini_provider_module
from app.main import create_app


class FakeModels:
    def __init__(self, response=None, error: Exception | None = None) -> None:
        self.response = response
        self.error = error
        self.calls: list[dict] = []

    async def generate_content(self, **kwargs):
        self.calls.append(kwargs)
        if self.error is not None:
            raise self.error
        if callable(self.response):
            return await self.response()
        return self.response


class FakeSdkClient:
    def __init__(self, models: FakeModels) -> None:
        self.models = models


class FakeResponse:
    def __init__(self, text: str | None, *, candidates=None, prompt_feedback=None, usage_metadata=None) -> None:
        self.text = text
        self.candidates = candidates or []
        self.prompt_feedback = prompt_feedback
        self.usage_metadata = usage_metadata


class FakeBlockedResponse:
    candidates = [type("Candidate", (), {"finish_reason": "SAFETY"})()]
    prompt_feedback = type("PromptFeedback", (), {"block_reason": "SAFETY"})()

    @property
    def text(self):
        raise ValueError("private provider details and key")


def run(coroutine):
    return asyncio.run(coroutine)


def make_provider(models: FakeModels, timeout_seconds: float = 1) -> GeminiProvider:
    return GeminiProvider(
        api_key="test-key",
        model="test-model",
        timeout_seconds=timeout_seconds,
        client=FakeSdkClient(models),
    )


def test_gemini_provider_parses_arabic_structured_answer_without_sources() -> None:
    models = FakeModels(
        response=FakeResponse(
            '{"segments":[{"type":"paragraph","text":"'
            '\\u0627\\u0644\\u0635\\u062f\\u0642 \\u0641\\u0636\\u064a\\u0644\\u0629"}],'
            '"needs_clarification":false}'
        )
    )
    answer = run(make_provider(models).generate_answer("\u0645\u0627 \u0647\u0648 \u0627\u0644\u0635\u062f\u0642\u061f"))

    assert answer.segments[0].type is SegmentType.paragraph
    assert answer.segments[0].text == "\u0627\u0644\u0635\u062f\u0642 \u0641\u0636\u064a\u0644\u0629"
    assert answer.segments[-1].type is SegmentType.explanation
    assert "\u0644\u064a\u0633\u062a \u0641\u062a\u0648\u0649" in answer.segments[-1].text
    assert answer.references == []
    assert answer.source_status is SourceStatus.unavailable
    assert answer.is_mock is False
    assert models.calls[0]["model"] == "test-model"
    assert models.calls[0]["config"]["response_mime_type"] == "application/json"
    assert "response_json_schema" in models.calls[0]["config"]
    assert "response_schema" not in models.calls[0]["config"]
    assert models.calls[0]["config"]["response_json_schema"] == _gemini_response_json_schema()
    assert "\u0628\u0627\u0644\u0644\u063a\u0629 \u0627\u0644\u0639\u0631\u0628\u064a\u0629" in models.calls[0]["config"]["system_instruction"]


def test_gemini_question_analysis_reuses_configured_client_model_and_timeout() -> None:
    usage = type("Usage", (), {
        "prompt_token_count": 120, "candidates_token_count": 48, "total_token_count": 168
    })()
    models = FakeModels(response=FakeResponse('{"intent":"unknown"}', usage_metadata=usage))
    provider = make_provider(models)
    response = run(provider.analyze_question_json(
        system_instruction="Fixed analysis instruction.",
        contents='{"question":"What is this?"}',
        response_schema={"type": "object"},
    ))

    assert response.text == '{"intent":"unknown"}'
    assert response.token_usage.prompt_tokens == 120
    assert response.token_usage.output_tokens == 48
    assert response.token_usage.total_tokens == 168
    assert len(models.calls) == 1
    call = models.calls[0]
    assert call["model"] == "test-model"
    assert call["contents"] == '{"question":"What is this?"}'
    assert call["config"]["system_instruction"] == "Fixed analysis instruction."
    assert call["config"]["response_mime_type"] == "application/json"
    assert call["config"]["response_json_schema"] == {"type": "object"}


def test_grounded_generation_receives_source_context_and_returns_only_allowed_evidence_ids():
    evidence = type("Evidence", (), {
        "passage_id": "passage-1",
        "prompt_record": lambda self: {"evidence_id": self.passage_id, "passage_type": "tafsir",
                                        "original_text": "Source text", "work": {"title": "Source"}},
    })()
    generation = FakeResponse(
        '{"segments":[{"type":"paragraph","text":"Supported explanation.",'
        '"evidence_ids":["passage-1"]}],"needs_clarification":false}'
    )
    verification = FakeResponse('{"segments":[{"segment_index":0,"supported":true}]}')
    responses = iter((generation, verification))

    async def next_response():
        return next(responses)

    models = FakeModels(response=next_response)
    answer = run(make_provider(models).generate_grounded_answer("Question", (evidence,)))
    assert answer.used_evidence_ids == ("passage-1",)
    assert answer.source_status is SourceStatus.available
    assert "Source text" in models.calls[0]["contents"]
    assert "لا تكتفِ بنقل الآية" in models.calls[0]["config"]["system_instruction"]
    assert "evidence_ids" in models.calls[0]["config"]["response_json_schema"]["$defs"]["_GeneratedGroundedSegment"]["properties"]
    assert "Verify support for each generated answer segment" in models.calls[1]["config"]["system_instruction"]
    assert "Source text" in models.calls[1]["contents"]


def test_grounded_generation_rejects_an_unsupported_religious_claim():
    evidence = type("Evidence", (), {
        "passage_id": "passage-1",
        "prompt_record": lambda self: {"evidence_id": self.passage_id, "original_text": "A limited source statement."},
    })()
    responses = iter((
        FakeResponse(
            '{"segments":[{"type":"paragraph","text":"An unsupported universal ruling.",'
            '"evidence_ids":["passage-1"]}],"needs_clarification":false}'
        ),
        FakeResponse('{"segments":[{"segment_index":0,"supported":false}]}'),
    ))

    async def next_response():
        return next(responses)

    models = FakeModels(response=next_response)
    answer = run(make_provider(models).generate_grounded_answer("Question", (evidence,)))
    assert answer.segments == []
    assert answer.references == []
    assert answer.used_evidence_ids == ()
    assert len(models.calls) == 2


def test_grounded_generation_rejects_an_unretrieved_evidence_id():
    evidence = type("Evidence", (), {"passage_id": "passage-1", "prompt_record": lambda self: {"evidence_id": self.passage_id}})()
    models = FakeModels(response=FakeResponse(
        '{"segments":[{"type":"paragraph","text":"Unsupported.",'
        '"evidence_ids":["not-retrieved"]}],"needs_clarification":false}'
    ))
    with pytest.raises(InvalidProviderResponseError):
        run(make_provider(models).generate_grounded_answer("Question", (evidence,)))


def test_evidence_assessment_accepts_only_validated_status_values():
    evidence = type("Evidence", (), {
        "passage_id": "passage-1",
        "prompt_record": lambda self: {"evidence_id": self.passage_id, "original_text": "Source text"},
    })()
    models = FakeModels(response=FakeResponse('{"status":"insufficient","accepted_evidence_ids":[]}'))
    result = run(make_provider(models).assess_evidence("Question", (evidence,)))
    assert result.status is EvidenceAssessmentStatus.insufficient
    assert result.accepted_evidence_ids == ()
    assert "Assess evidence sufficiency only" in models.calls[0]["config"]["system_instruction"]


def test_evidence_assessment_returns_only_model_selected_candidate_ids():
    first = type("Evidence", (), {"passage_id": "passage-1", "prompt_record": lambda self: {"evidence_id": self.passage_id}})()
    second = type("Evidence", (), {"passage_id": "passage-2", "prompt_record": lambda self: {"evidence_id": self.passage_id}})()
    models = FakeModels(response=FakeResponse(
        '{"status":"sufficient","accepted_evidence_ids":["passage-2"]}'))
    result = run(make_provider(models).assess_evidence("Question", (first, second)))
    assert result.status is EvidenceAssessmentStatus.sufficient
    assert result.accepted_evidence_ids == ("passage-2",)


def test_evidence_assessment_rejects_unretrieved_or_empty_sufficient_selection():
    evidence = type("Evidence", (), {"passage_id": "passage-1", "prompt_record": lambda self: {}})()
    for body in (
        '{"status":"sufficient","accepted_evidence_ids":["outside"]}',
        '{"status":"sufficient","accepted_evidence_ids":[]}',
    ):
        provider = make_provider(FakeModels(response=FakeResponse(body)))
        with pytest.raises(InvalidProviderResponseError):
            run(provider.assess_evidence("Question", (evidence,)))


def test_evidence_assessment_rejects_unrecognized_status():
    evidence = type("Evidence", (), {"passage_id": "passage-1", "prompt_record": lambda self: {}})()
    models = FakeModels(response=FakeResponse(
        '{"status":"answer_it_anyway","accepted_evidence_ids":[]}'))
    with pytest.raises(InvalidProviderResponseError):
        run(make_provider(models).assess_evidence("Question", (evidence,)))


def test_gemini_question_analysis_maps_timeout_without_leaking_provider_details() -> None:
    async def slow_response():
        await asyncio.sleep(0.03)
        return FakeResponse('{"intent":"unknown"}')

    provider = make_provider(FakeModels(response=slow_response), timeout_seconds=0.001)
    with pytest.raises(ProviderTimeoutError, match="analysis request timed out"):
        run(provider.analyze_question_json(
            system_instruction="Fixed analysis instruction.",
            contents='{"question":"question"}',
            response_schema={"type": "object"},
        ))


def test_gemini_json_schema_matches_answer_contract_and_supported_keywords() -> None:
    schema = _gemini_response_json_schema()

    assert schema["type"] == "object"
    assert schema["additionalProperties"] is False
    assert set(schema["properties"]) == {"segments", "needs_clarification"}
    assert schema["required"] == ["segments"]
    segment_schema = schema["$defs"]["_GeneratedSegment"]
    assert segment_schema["additionalProperties"] is False
    assert set(segment_schema["properties"]) == {"type", "text"}
    assert segment_schema["properties"]["type"]["enum"] == [
        "heading", "paragraph", "bullet", "explanation"
    ]
    assert schema["properties"]["segments"]["items"]["$ref"] == "#/$defs/_GeneratedSegment"

    supported = {
        "$defs", "$ref", "type", "title", "enum", "items", "minItems",
        "properties", "additionalProperties", "required"
    }
    unsupported = {"default", "minLength"}

    def check_schema(node) -> None:
        assert not (node.keys() & unsupported)
        assert node.keys() <= supported
        for key, value in node.items():
            if key in {"properties", "$defs"}:
                for child in value.values():
                    check_schema(child)
            elif key == "items":
                check_schema(value)

    check_schema(schema)


def test_gemini_without_retrieval_fails_closed_without_calling_model() -> None:
    models = FakeModels(
        response=FakeResponse(
            '{"segments":[{"type":"paragraph","text":"A general answer."}],'
            '"needs_clarification":false}'
        )
    )
    response = TestClient(create_app(make_provider(models))).post(
        "/v1/assistant/answer", json={"question": "A valid question"}
    )
    assert response.status_code == 200
    body = response.json()
    assert set(body) == {"segments", "references", "sourceStatus", "isMock", "needsClarification", "retrievalStatus", "answerStatus"}
    assert body["references"] == []
    assert body["sourceStatus"] == "unavailable"
    assert body["retrievalStatus"] == "unavailable"
    assert body["answerStatus"] == "abstained"
    assert body["isMock"] is False
    assert len(models.calls) == 0


def test_official_sdk_client_can_be_constructed_and_closed_without_network() -> None:
    provider = GeminiProvider(
        api_key="test-key",
        model="gemini-3.8-flash",
    )
    assert type(provider._client.models).__name__ == "AsyncModels"
    assert provider._timeout_seconds == 90
    run(provider.aclose())


def test_ninety_second_timeout_matches_http_and_async_limits(monkeypatch, caplog) -> None:
    caplog.set_level(logging.INFO)
    from google import genai

    captured = {}

    class FakeAioClient:
        models = FakeModels(
            response=FakeResponse(
                '{"segments":[{"type":"paragraph","text":"timed answer"}]}'
            )
        )

    class FakeSdkClient:
        aio = FakeAioClient()

    def fake_client(**kwargs):
        captured.update(kwargs)
        return FakeSdkClient()

    timeout_values = []

    @asynccontextmanager
    async def fake_async_timeout(seconds):
        timeout_values.append(seconds)
        yield

    monkeypatch.setattr(genai, "Client", fake_client)
    monkeypatch.setattr(gemini_provider_module.asyncio, "timeout", fake_async_timeout)
    provider = GeminiProvider(api_key="test-key", model="gemini-3.8-flash")

    assert captured["http_options"].timeout == 90000
    assert captured["http_options"].retry_options.attempts == 3
    run(provider.generate_answer("question"))
    assert timeout_values == [90]
    assert "duration_ms=" in caplog.text


@pytest.mark.parametrize(
    "text",
    [
        None,
        "",
        "not-json",
        '{"segments":[]}',
        '{"segments":[{"type":"paragraph","text":""}]}',
        '{"segments":[{"type":"quranVerse","text":"invented quote"}]}'
    ],
)
def test_empty_or_invalid_gemini_output_maps_to_invalid_response(text: str | None) -> None:
    with pytest.raises(InvalidProviderResponseError):
        run(make_provider(FakeModels(response=FakeResponse(text))).generate_answer("question"))


def test_missing_text_logs_safe_extract_diagnostics(caplog) -> None:
    question = "private question must not appear in logs"
    with pytest.raises(InvalidProviderResponseError):
        run(make_provider(FakeModels(response=FakeBlockedResponse())).generate_answer(question))

    assert "stage=extract_text" in caplog.text
    assert "model=test-model" in caplog.text
    assert "exception_type=ValueError" in caplog.text
    assert "candidate_count=1" in caplog.text
    assert "finish_reason=SAFETY" in caplog.text
    assert "block_reason=SAFETY" in caplog.text
    assert "has_text=False" in caplog.text
    assert question not in caplog.text
    assert "private provider details" not in caplog.text
    assert "test-key" not in caplog.text


def test_invalid_json_logs_only_stage_and_text_length(caplog) -> None:
    private_output = '{"private":"response payload", not-json'
    with pytest.raises(InvalidProviderResponseError):
        run(make_provider(FakeModels(response=FakeResponse(private_output))).generate_answer("question"))

    assert "stage=json_parse" in caplog.text
    assert f"text_length={len(private_output)}" in caplog.text
    assert "private response payload" not in caplog.text
    assert "test-key" not in caplog.text


def test_schema_validation_logs_only_location_and_type(caplog) -> None:
    private_output = '{"segments":[{"type":"quranVerse","text":"private generated quote"}]}'
    with pytest.raises(InvalidProviderResponseError):
        run(make_provider(FakeModels(response=FakeResponse(private_output))).generate_answer("question"))

    assert "stage=schema_validation" in caplog.text
    assert "literal_error" in caplog.text
    assert "private generated quote" not in caplog.text
    assert "test-key" not in caplog.text


def test_model_cannot_return_references_outside_the_allowed_schema() -> None:
    text = '{"segments":[{"type":"paragraph","text":"answer"}],"references":[]}'
    with pytest.raises(InvalidProviderResponseError):
        run(make_provider(FakeModels(response=FakeResponse(text))).generate_answer("question"))


def test_gemini_timeout_maps_to_provider_timeout_and_logs_duration(caplog) -> None:
    async def slow_response():
        await asyncio.sleep(0.1)
        return FakeResponse('{"segments":[{"type":"paragraph","text":"late"}]}')

    with pytest.raises(ProviderTimeoutError):
        run(make_provider(FakeModels(response=slow_response), timeout_seconds=0.01).generate_answer("question"))
    assert "failure_kind=local_timeout" in caplog.text
    assert "duration_ms=" in caplog.text


class FakeApiError(Exception):
    def __init__(self, code: int, message: str | None = None) -> None:
        super().__init__("sensitive provider response and key")
        self.code = code
        self.status = "INVALID_ARGUMENT" if code == 400 else "UNAVAILABLE"
        self.message = message


@pytest.mark.parametrize(
    ("status", "expected_error", "failure_kind"),
    [
        (429, ProviderRateLimitError, "gemini_http_429"),
        (503, ProviderUnavailableError, "provider_http_error"),
        (504, ProviderTimeoutError, "gemini_http_504"),
        (400, ProviderRequestRejectedError, "provider_http_error"),
    ],
)
def test_gemini_http_errors_are_mapped(
    status: int, expected_error: type[Exception], failure_kind: str, caplog
) -> None:
    with pytest.raises(expected_error):
        run(make_provider(FakeModels(error=FakeApiError(status))).generate_answer("question"))
    assert f"failure_kind={failure_kind}" in caplog.text
    assert "duration_ms=" in caplog.text


def test_connection_error_is_distinct_and_logs_duration(caplog) -> None:
    class ConnectError(Exception):
        pass

    with pytest.raises(ProviderUnavailableError):
        run(make_provider(FakeModels(error=ConnectError("offline"))).generate_answer("question"))
    assert "failure_kind=connection_error" in caplog.text
    assert "duration_ms=" in caplog.text


def test_unexpected_client_failure_is_not_exposed_or_misclassified() -> None:
    with pytest.raises(ProviderInternalError) as error:
        run(make_provider(FakeModels(error=RuntimeError("private failure"))).generate_answer("question"))
    assert "private failure" not in str(error.value)


def test_gemini_without_retrieval_does_not_send_question_or_expose_provider_error(caplog) -> None:
    question = "private question must not be logged"
    private_error = ClientError(
        400,
        {
            "error": {
                "status": "INVALID_ARGUMENT",
                "message": (
                    'Invalid JSON payload. Unknown name "response_schema" at generation_config. '
                    f"Question was {question}; api_key=test-key. "
                    "Headers: Authorization: Bearer secret-header"
                ),
            }
        },
    )
    models = FakeModels(error=private_error)
    response = TestClient(create_app(make_provider(models))).post(
        "/v1/assistant/answer", json={"question": question}
    )

    assert response.status_code == 200
    assert response.json()["retrievalStatus"] == "unavailable"
    assert len(models.calls) == 0
    assert "stage=generate_content" not in caplog.text
    assert "private payload" not in caplog.text
    assert question not in caplog.text
    assert "test-key" not in caplog.text
    assert "secret-header" not in caplog.text
    assert "Headers:" not in caplog.text
    assert "private payload" not in response.text
    assert "test-key" not in response.text
