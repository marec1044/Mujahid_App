from __future__ import annotations

import asyncio
import hashlib
import json
from datetime import datetime, timedelta, timezone
from pathlib import Path

import pytest

from app.domain.answer import AnswerSegment, AssistantAnswer, EvidenceAssessment, EvidenceAssessmentStatus, SegmentType, SourceStatus
from app.knowledge.query_understanding import QuestionAnalysisResponse
from app.knowledge.retrieval.cloud_provider import normalize_cloud_passage
from app.scripts import run_q014_e2e_local as runner
from test_cloud_knowledge_retrieval import _row


QUESTION = "ما الذي يطلبه حديث «لا يؤمن أحدكم حتى يحب لأخيه ما يحب لنفسه» من المسلم؟"
SECRET_SENTINEL = "do-not-log-this-secret"


def _cache(tmp_path: Path, *, refreshed_at: datetime | None = None) -> tuple[Path, str]:
    text = QUESTION
    row = _row("00000000-0000-0000-0000-000000000001", text=text)
    record = normalize_cloud_passage(row, {})
    corpus = tmp_path / "corpus.jsonl"
    corpus.write_text(json.dumps(record, ensure_ascii=False) + "\n", encoding="utf-8")
    digest = hashlib.sha256(corpus.read_bytes()).hexdigest()
    corpus.rename(tmp_path / f"corpus-{digest}.jsonl")
    manifest = {
        "format_version": 1, "filename": f"corpus-{digest}.jsonl", "sha256": digest,
        "record_count": 1,
        "refreshed_at": (refreshed_at or datetime.now(timezone.utc)).isoformat(),
        "eligibility": ["rights_status=approved", "review_status=approved", "publication_status=published"],
        "page_size": 500, "fts_probe_hits": 1,
    }
    (tmp_path / "active.json").write_text(json.dumps(manifest), encoding="utf-8")
    return tmp_path, digest


def test_old_integrity_verified_cache_is_accepted_for_the_session_run(tmp_path, monkeypatch):
    cache_dir, digest = _cache(tmp_path, refreshed_at=datetime.now(timezone.utc) - timedelta(seconds=301))
    case = {"id": "Q014", "question": QUESTION, "evidence_ids": []}
    gold = tmp_path / "gold.json"
    gold.write_text(json.dumps({"groups": {"user_facing": [case]}}), encoding="utf-8")
    gold_hash = hashlib.sha256(gold.read_bytes()).hexdigest()
    monkeypatch.setattr(runner, "GOLD_PATH", gold)
    monkeypatch.setattr(runner, "EXPECTED_GOLD_SHA256", gold_hash)
    monkeypatch.setattr(runner, "EXPECTED_CACHE_SHA256", digest)
    monkeypatch.setattr(runner, "EXPECTED_RECORDS", 1)
    monkeypatch.setattr(runner, "GeminiProvider", _FakeGemini)

    provider = _FakeGemini()
    result = asyncio.run(
        runner.execute_run(tmp_path / "result.json", cache_dir=cache_dir, provider=provider)
    )
    assert result["result"] == "COMPLETED"
    assert result["cache_age_seconds_at_preflight"] > 300
    assert "cache_ttl_seconds" not in result
    assert result["gemini_call_count"] > 0


def test_cache_hash_mismatch_is_rejected_before_index_or_model(tmp_path):
    cache_dir, _digest = _cache(tmp_path)
    with pytest.raises(runner.PreflightError, match="active_manifest_contract_mismatch"):
        runner.verify_active_cache(cache_dir, expected_sha256="0" * 64, expected_records=1)


def test_cache_preflight_checks_exact_gold_and_cache_fingerprints(tmp_path):
    cache_dir, digest = _cache(tmp_path)
    manifest, corpus, age = runner.verify_active_cache(
        cache_dir, expected_sha256=digest, expected_records=1,
    )
    assert manifest["sha256"] == hashlib.sha256(corpus.read_bytes()).hexdigest()
    assert age >= 0


class _FakeGemini:
    async def analyze_question_json(self, *, system_instruction, contents, response_schema):
        if "Verify support" in system_instruction:
            text = json.dumps({"segments": [{"segment_index": 0, "supported": True}]})
        elif "Assess evidence sufficiency" in system_instruction:
            raise AssertionError("assessment uses the provider's typed method")
        else:
            text = json.dumps({
                "intent": "request_explanation", "topic": "حديث المحبة", "sub_questions": [],
                "ambiguities": [], "needs_clarification": False, "clarification_question": None,
                "search_queries": [QUESTION],
            }, ensure_ascii=False)
        return QuestionAnalysisResponse(text=text)

    async def assess_evidence(self, question, evidence):
        return EvidenceAssessment(EvidenceAssessmentStatus.sufficient, (evidence[0].passage_id,))

    async def generate_grounded_answer(self, question, evidence):
        answer = await self.generate_answer(question, evidence)
        await self._verify_grounded_segments(question, answer, evidence)
        return answer

    async def generate_answer(self, question, evidence=()):
        return AssistantAnswer(
            [AnswerSegment(SegmentType.paragraph, "شرح مستند.", (evidence[0].passage_id,))],
            source_status=SourceStatus.available, is_mock=False,
            used_evidence_ids=(evidence[0].passage_id,),
        )

    async def _verify_grounded_segments(self, question, answer, evidence):
        # The mock returns the same typed support contract as the real adapter.
        return True


def test_runner_executes_answer_question_and_records_bound_references(tmp_path, monkeypatch):
    cache_dir, digest = _cache(tmp_path)
    gold_case = {"id": "Q014", "question": QUESTION, "evidence_ids": []}
    gold = tmp_path / "gold.json"
    gold.write_text(json.dumps({"groups": {"user_facing": [gold_case]}}), encoding="utf-8")
    gold_hash = hashlib.sha256(gold.read_bytes()).hexdigest()
    monkeypatch.setattr(runner, "GOLD_PATH", gold)
    monkeypatch.setattr(runner, "EXPECTED_GOLD_SHA256", gold_hash)
    monkeypatch.setattr(runner, "EXPECTED_CACHE_SHA256", digest)
    monkeypatch.setattr(runner, "EXPECTED_RECORDS", 1)
    monkeypatch.setattr(runner, "GeminiProvider", _FakeGemini)
    monkeypatch.delenv("KNOWLEDGE_CACHE_TTL_SECONDS", raising=False)

    out = tmp_path / "run.json"
    result = asyncio.run(runner.execute_run(out, cache_dir=cache_dir, provider=_FakeGemini()))
    saved = json.loads(out.read_text(encoding="utf-8"))
    assert result["result"] == "COMPLETED"
    assert saved["query_understanding"]["semantic_status"] == "semantic_success"
    assert saved["search_queries_used"]
    assert saved["retrieval"]["merged_status"] == "success"
    assert saved["evidence_assessment"]["accepted_ids"]
    assert saved["generation_input"]["accepted_evidence"]
    assert saved["post_generation_support_check"]["status"] == "supported"
    assert saved["reference_integrity"] is True
    assert saved["gemini_call_count"] >= 1


def test_gemini_trace_records_error_type_without_exception_text_or_secret():
    class FailingProvider(_FakeGemini):
        async def analyze_question_json(self, **kwargs):
            raise RuntimeError(SECRET_SENTINEL)

    trace = {}
    provider = FailingProvider()
    originals = runner.install_gemini_trace(provider, trace)
    with pytest.raises(RuntimeError):
        asyncio.run(provider.analyze_question_json(system_instruction="x", contents="y", response_schema={}))
    runner.restore_methods(provider, originals)
    output = json.dumps(trace)
    assert SECRET_SENTINEL not in output
    assert "Authorization" not in output
    assert trace["gemini_calls"][0]["error_type"] == "RuntimeError"
