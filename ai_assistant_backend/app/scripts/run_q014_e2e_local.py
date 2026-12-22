"""Run the real Q014 answer pipeline using only a verified local cache.

The script intentionally uses the application use case and real Gemini adapter.
Its retrieval adapter is a narrow async bridge to LocalKnowledgeRetriever; it has
no repository/client capable of contacting Supabase.
"""
from __future__ import annotations

import argparse
import asyncio
import copy
import hashlib
import json
import os
import sys
import time
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Iterable

from dotenv import load_dotenv

from app.application.answer_question import AnswerQuestion, AnswerQuestionInput
from app.domain.answer import EvidenceAssessment
from app.infrastructure.gemini_provider import GeminiProvider
from app.knowledge.query_understanding import QueryUnderstandingService, QueryUnderstandingResult, UnderstoodQuestion
from app.knowledge.retrieval.cloud_provider import (
    RetrievalOptions,
    RetrievalResult,
    RetrievalStatus as ProviderRetrievalStatus,
    _iter_jsonl,
    _validate_cached_corpus,
)
from app.knowledge.retrieval.local_retriever import LocalKnowledgeRetriever

BACKEND_ROOT = Path(__file__).resolve().parents[2]
PROJECT_ROOT = BACKEND_ROOT.parent
GOLD_PATH = PROJECT_ROOT / "reports/rag_integration_audit/retrieval_benchmark/gold_set_repair/proposed_gold_set.json"
EXPECTED_GOLD_SHA256 = "cc76b281ebd80dcd78014464c31609545bc2c74bbef6d2e7f5ca4a8486809883"
EXPECTED_CACHE_SHA256 = "bc25407b153b5b79d2cda9445dfee2e04eba421476514b860428a84530e83cc4"
EXPECTED_RECORDS = 44421


class PreflightError(RuntimeError):
    """Safe refusal raised before any model call or network-capable component."""


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def load_q014(path: Path | None = None) -> tuple[dict[str, Any], str]:
    path = path or GOLD_PATH
    gold_hash = sha256_file(path)
    if gold_hash != EXPECTED_GOLD_SHA256:
        raise PreflightError("gold_fingerprint_mismatch")
    document = json.loads(path.read_text(encoding="utf-8"))
    cases = document.get("groups", {}).get("user_facing")
    if not isinstance(cases, list):
        raise PreflightError("gold_user_facing_group_missing")
    matches = [item for item in cases if isinstance(item, dict) and item.get("id") == "Q014"]
    if len(matches) != 1 or not isinstance(matches[0].get("question"), str):
        raise PreflightError("q014_missing_or_duplicated")
    return matches[0], gold_hash


def verify_active_cache(
    cache_dir: Path,
    *,
    now: datetime | None = None,
    expected_sha256: str = EXPECTED_CACHE_SHA256,
    expected_records: int = EXPECTED_RECORDS,
) -> tuple[dict[str, Any], Path, float]:
    """Read-only verification. Never constructs CloudKnowledgeRetrievalProvider."""
    if expected_records < 1:
        raise PreflightError("cache_preflight_configuration_invalid")
    manifest_path = cache_dir / "active.json"
    try:
        manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    except (OSError, ValueError, TypeError):
        raise PreflightError("active_manifest_unreadable") from None
    required = {
        "format_version", "filename", "sha256", "record_count", "refreshed_at",
        "eligibility", "page_size", "fts_probe_hits",
    }
    if not isinstance(manifest, dict) or set(manifest) != required or manifest.get("format_version") != 1:
        raise PreflightError("active_manifest_invalid")
    filename, digest, count = manifest.get("filename"), manifest.get("sha256"), manifest.get("record_count")
    if (not isinstance(filename, str) or Path(filename).name != filename
            or not isinstance(digest, str) or digest != expected_sha256
            or filename != f"corpus-{digest}.jsonl"
            or not isinstance(count, int) or isinstance(count, bool) or count != expected_records
            or manifest.get("eligibility") != [
                "rights_status=approved", "review_status=approved", "publication_status=published"
            ]):
        raise PreflightError("active_manifest_contract_mismatch")
    try:
        refreshed_at = datetime.fromisoformat(manifest["refreshed_at"])
    except (TypeError, ValueError):
        raise PreflightError("cache_timestamp_invalid") from None
    if refreshed_at.tzinfo is None or refreshed_at.utcoffset() is None:
        raise PreflightError("cache_timestamp_timezone_missing")
    current = now or datetime.now(timezone.utc)
    age = max(0.0, (current.astimezone(timezone.utc) - refreshed_at.astimezone(timezone.utc)).total_seconds())
    corpus_path = cache_dir / filename
    if not corpus_path.is_file() or sha256_file(corpus_path) != digest:
        raise PreflightError("cache_corpus_hash_mismatch")
    try:
        _validate_cached_corpus(corpus_path, count)
    except Exception as exc:
        raise PreflightError(f"cache_corpus_invalid:{type(exc).__name__}") from None
    return manifest, corpus_path, age


class LocalOnlyRetriever:
    """Async adapter matching production retrieval result contracts, no Cloud path."""

    def __init__(self, retriever: LocalKnowledgeRetriever, cache_age_seconds: float) -> None:
        self.retriever = retriever
        self.cache_age_seconds = cache_age_seconds
        self.calls: list[dict[str, Any]] = []

    async def retrieve_many(self, queries: Iterable[Any], options: RetrievalOptions | None = None) -> tuple[RetrievalResult, ...]:
        selected = options or RetrievalOptions()
        results = []
        for query in tuple(queries):
            text = query.original_text if isinstance(query, (UnderstoodQuestion, QueryUnderstandingResult)) else query
            search_kwargs = {
                "method": selected.method,
                "top_k": selected.top_k,
                "work_types": set(selected.work_types) if selected.work_types else None,
                "passage_types": set(selected.passage_types) if selected.passage_types else None,
            }
            page = (self.retriever.search_understood(query, **search_kwargs)
                    if isinstance(query, (UnderstoodQuestion, QueryUnderstandingResult))
                    else self.retriever.search(query, **search_kwargs))
            result = RetrievalResult(
                ProviderRetrievalStatus.SUCCESS if page.hits else ProviderRetrievalStatus.NO_RESULTS,
                text, page.hits, page.candidate_count, self.cache_age_seconds, "local_cache_only",
            )
            results.append(result)
            self.calls.append({
                "query": text,
                "status": result.status.value,
                "candidate_count": page.candidate_count,
                "hits": [hit_record(hit, rank) for rank, hit in enumerate(page.hits, 1)],
            })
        return tuple(results)


def hit_record(hit: Any, rank: int) -> dict[str, Any]:
    return {
        "rank": rank, "passage_id": hit.passage_id, "passage_key": hit.passage_key,
        "passage_type": hit.passage_type, "score": hit.score, "method": hit.method,
        "matched_query_terms": list(hit.matched_query_terms), "text": hit.original_text,
        "locator": hit.locator, "work": hit.source_work, "edition": hit.source_edition,
        "quran_metadata": hit.quran_metadata, "quran_surah": hit.quran_surah,
        "hadith_metadata": hit.hadith_metadata, "hadith_assessments": list(hit.hadith_assessments),
    }


class TracedAnswerQuestion(AnswerQuestion):
    def __init__(self, *args: Any, trace: dict[str, Any], **kwargs: Any) -> None:
        super().__init__(*args, **kwargs)
        self.trace = trace

    def _search_queries(self, understood: Any, original_question: str, *, max_queries: int = 5) -> tuple[str, ...]:
        queries = AnswerQuestion._search_queries(understood, original_question, max_queries=max_queries)
        self.trace["search_queries_used"] = list(queries)
        return queries

    def _merge_retrieval_results(self, results: list[RetrievalResult], original_question: str, *, top_k: int) -> RetrievalResult:
        merged = AnswerQuestion._merge_retrieval_results(results, original_question, top_k=top_k)
        self.trace["retrieval"] = {
            "query_results": [
                {"query": result.query, "status": result.status.value, "candidate_count": result.candidate_count,
                 "failure_category": result.failure_category, "partial_failure": result.partial_failure,
                 "hits": [hit_record(hit, rank) for rank, hit in enumerate(result.hits, 1)]}
                for result in results
            ],
            "merged_status": merged.status.value,
            "partial_failure": merged.partial_failure,
            "hits": [hit_record(hit, rank) for rank, hit in enumerate(merged.hits, 1)],
        }
        return merged


class TracingQueryUnderstandingService(QueryUnderstandingService):
    def __init__(self, provider: Any, trace: dict[str, Any]) -> None:
        super().__init__(provider)
        self.trace = trace

    async def analyze(self, question: str) -> QueryUnderstandingResult:
        started = time.perf_counter()
        result = await super().analyze(question)
        self.trace["query_understanding"] = {
            "original_text": result.original_text, "search_text": result.search_text,
            "intent": result.intent.value, "topic": result.topic,
            "sub_questions": list(result.sub_questions), "ambiguities": list(result.ambiguities),
            "needs_clarification": result.needs_clarification,
            "clarification_question": result.clarification_question,
            "search_queries": list(result.search_queries), "semantic_status": result.semantic_status,
            "fallback_reason": result.fallback_reason,
            "duration_ms": round((time.perf_counter() - started) * 1000, 2),
        }
        return result


def install_gemini_trace(provider: GeminiProvider, trace: dict[str, Any]) -> list[tuple[str, Any]]:
    """Wrap real provider methods and delegate every call unchanged."""
    originals: list[tuple[str, Any]] = []
    stage = {"name": "query_understanding"}
    for name in ("analyze_question_json", "assess_evidence", "generate_grounded_answer", "generate_answer", "_verify_grounded_segments"):
        original = getattr(provider, name)
        originals.append((name, original))

        if name == "analyze_question_json":
            async def observed_analyze(*args: Any, __original=original, **kwargs: Any):
                call_stage = stage["name"]
                started = time.perf_counter()
                entry: dict[str, Any] = {"stage": call_stage, "started_at_utc": datetime.now(timezone.utc).isoformat()}
                try:
                    response = await __original(*args, **kwargs)
                    usage = response.token_usage.model_dump(mode="json") if response.token_usage else None
                    entry.update({"status": "success", "token_usage": usage})
                    return response
                except Exception as exc:
                    entry.update({"status": "failed", "error_type": type(exc).__name__})
                    raise
                finally:
                    entry["duration_ms"] = round((time.perf_counter() - started) * 1000, 2)
                    trace.setdefault("gemini_calls", []).append(entry)
            setattr(provider, name, observed_analyze)
        elif name == "assess_evidence":
            async def observed_assess(question: str, evidence: tuple[Any, ...], __original=original):
                stage["name"] = "evidence_assessment"
                started = time.perf_counter()
                try:
                    result = await __original(question, evidence)
                    accepted = list(result.accepted_evidence_ids)
                    all_ids = [item.passage_id for item in evidence]
                    trace["evidence_assessment"] = {
                        "status": result.status.value, "candidate_ids": all_ids,
                        "accepted_ids": accepted,
                        "rejected_ids": [item for item in all_ids if item not in set(accepted)],
                        "duration_ms": round((time.perf_counter() - started) * 1000, 2),
                    }
                    return result
                except Exception as exc:
                    trace["evidence_assessment"] = {"status": "failed", "error_type": type(exc).__name__}
                    raise
            setattr(provider, name, observed_assess)
        elif name == "generate_grounded_answer":
            async def observed_grounded(question: str, evidence: tuple[Any, ...], __original=original):
                stage["name"] = "grounded_generation"
                trace["generation_input"] = {
                    "question": question,
                    "accepted_evidence": [item.prompt_record() for item in evidence],
                }
                started = time.perf_counter()
                try:
                    answer = await __original(question, evidence)
                    trace["generated_answer"] = {
                        "segments": [{"type": item.type.value, "text": item.text,
                                      "evidence_ids": list(item.evidence_ids)} for item in answer.segments],
                        "used_evidence_ids": list(answer.used_evidence_ids),
                    }
                    return answer
                except Exception as exc:
                    trace["generation_error"] = {"error_type": type(exc).__name__}
                    raise
                finally:
                    trace["generation_duration_ms"] = round((time.perf_counter() - started) * 1000, 2)
            setattr(provider, name, observed_grounded)
        elif name == "generate_answer":
            async def observed_generate(question: str, evidence: tuple[Any, ...] = (), __original=original):
                started = time.perf_counter()
                entry: dict[str, Any] = {"stage": "grounded_generation", "started_at_utc": datetime.now(timezone.utc).isoformat()}
                try:
                    result = await __original(question, evidence)
                    entry.update({"status": "success", "token_usage": None})
                    return result
                except Exception as exc:
                    entry.update({"status": "failed", "error_type": type(exc).__name__})
                    raise
                finally:
                    entry["duration_ms"] = round((time.perf_counter() - started) * 1000, 2)
                    trace.setdefault("gemini_calls", []).append(entry)
                    trace["generation_model_duration_ms"] = entry["duration_ms"]
            setattr(provider, name, observed_generate)
        else:
            async def observed_support(question: str, answer: Any, evidence: tuple[Any, ...], __original=original):
                stage["name"] = "post_generation_support_check"
                started = time.perf_counter()
                try:
                    result = await __original(question, answer, evidence)
                    trace["post_generation_support_check"] = {
                        "status": "supported" if result else "unsupported",
                        "duration_ms": round((time.perf_counter() - started) * 1000, 2),
                    }
                    return result
                except Exception as exc:
                    trace["post_generation_support_check"] = {"status": "failed", "error_type": type(exc).__name__}
                    raise
            setattr(provider, name, observed_support)
    return originals


def restore_methods(provider: GeminiProvider, originals: list[tuple[str, Any]]) -> None:
    for name, method in originals:
        setattr(provider, name, method)


def answer_record(answer: Any) -> dict[str, Any]:
    return {
        "answer_status": answer.answer_status.value,
        "retrieval_status": answer.retrieval_status.value,
        "needs_clarification": answer.needs_clarification,
        "segments": [{"type": item.type.value, "text": item.text, "evidence_ids": list(item.evidence_ids)}
                     for item in answer.segments],
        "used_evidence_ids": list(answer.used_evidence_ids),
        "references": [{
            "source_id": item.source_id, "source_work_id": item.source_work_id,
            "source_edition_id": item.source_edition_id, "title": item.title,
            "source_type": item.source_type, "work_type": item.work_type,
            "locator": item.locator, "position": item.position,
            "hadith_number": item.hadith_number, "numbering_scheme": item.numbering_scheme,
            "quoted_text": item.quoted_text,
        } for item in answer.references],
    }


async def execute_run(output_path: Path, *, cache_dir: Path | None = None, provider: Any | None = None,
                      now: datetime | None = None) -> dict[str, Any]:
    load_dotenv(BACKEND_ROOT / ".env", override=False)
    case, gold_hash = load_q014()
    active_cache_dir = cache_dir or Path(os.getenv("KNOWLEDGE_CACHE_DIR", "") or BACKEND_ROOT / ".cache/knowledge-retrieval")
    if not active_cache_dir.is_absolute():
        active_cache_dir = BACKEND_ROOT / active_cache_dir
    manifest, corpus_path, age = verify_active_cache(
        active_cache_dir, now=now,
        expected_sha256=EXPECTED_CACHE_SHA256,
        expected_records=EXPECTED_RECORDS,
    )

    # All integrity checks complete before Gemini is constructed.
    retriever = LocalKnowledgeRetriever(_iter_jsonl(corpus_path))
    if retriever.document_count != manifest["record_count"] or retriever.probe_indexed_term() < 1:
        retriever.close()
        raise PreflightError("cache_fts5_validation_failed")
    refreshed_at = datetime.fromisoformat(manifest["refreshed_at"])
    age = max(0.0, ((now or datetime.now(timezone.utc)).astimezone(timezone.utc)
                    - refreshed_at.astimezone(timezone.utc)).total_seconds())
    if provider is None:
        from app.main import build_provider_from_environment
        provider = build_provider_from_environment()
    if not isinstance(provider, GeminiProvider):
        retriever.close()
        raise PreflightError("configured_provider_is_not_gemini")
    trace: dict[str, Any] = {
        "run_at_utc": datetime.now(timezone.utc).isoformat(),
        "question_id": "Q014", "question": case["question"],
        "gold_fingerprint": gold_hash, "gold_path": str(GOLD_PATH),
        "cache_fingerprint": manifest["sha256"], "cache_record_count": manifest["record_count"],
        "cache_refreshed_at": manifest["refreshed_at"], "cache_age_seconds_at_preflight": round(age, 2),
        "cache_policy": "verified local generation; no TTL or Supabase refresh in this run",
        "network_policy": "local cache only; no Supabase repository is constructed",
        "model": os.getenv("GEMINI_MODEL", "gemini-3.8-flash").strip(),
        "gold_evidence_ids": case.get("evidence_ids", []),
    }
    local_retriever = LocalOnlyRetriever(retriever, age)
    trace["retrieval_calls"] = local_retriever.calls
    originals = install_gemini_trace(provider, trace)
    analysis = TracingQueryUnderstandingService(provider, trace)
    use_case = TracedAnswerQuestion(provider, local_retriever, analysis, trace=trace)
    try:
        answer = await use_case.execute(AnswerQuestionInput(question=case["question"]))
        trace["final_answer"] = answer_record(answer)
        retrieved_ids = {hit["passage_id"] for result in trace.get("retrieval", {}).get("query_results", [])
                         for hit in result.get("hits", [])}
        trace["reference_integrity"] = all(
            ref.get("source_id") in retrieved_ids and ref.get("source_id") in set(answer.used_evidence_ids)
            for ref in trace["final_answer"]["references"]
        )
        if answer.references and not trace["reference_integrity"]:
            trace["result"] = "FAIL_REFERENCE_INTEGRITY"
        elif answer.answer_status.value == "answered" and not answer.references:
            trace["result"] = "FAIL_MISSING_REFERENCES"
        else:
            trace["result"] = "COMPLETED"
    except Exception as exc:
        trace["result"] = "ERROR"
        trace["error_type"] = type(exc).__name__
        raise
    finally:
        trace["gemini_call_count"] = len(trace.get("gemini_calls", []))
        restore_methods(provider, originals)
        retriever.close()
        output_path.parent.mkdir(parents=True, exist_ok=True)
        output_path.write_text(json.dumps(trace, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return trace


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path,
                        default=BACKEND_ROOT / ".cache/q014-e2e/latest.json",
                        help="local diagnostic JSON path (default is gitignored under .cache)")
    args = parser.parse_args(argv)
    try:
        result = asyncio.run(execute_run(args.output))
    except PreflightError as exc:
        print(f"PREFLIGHT_FAILED: {exc}", file=sys.stderr)
        return 2
    except Exception as exc:
        print(f"Q014_FAILED: {type(exc).__name__}", file=sys.stderr)
        return 1
    print(json.dumps({
        "result": result["result"], "question_id": "Q014",
        "cache_fingerprint": result["cache_fingerprint"], "gold_fingerprint": result["gold_fingerprint"],
        "gemini_call_count": result["gemini_call_count"], "output": str(args.output),
    }, ensure_ascii=False))
    return 0 if result["result"] == "PASS" else 1


if __name__ == "__main__":
    raise SystemExit(main())
