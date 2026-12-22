"""Evaluate local FTS5 BM25 and lexical-coverage rankings on the repaired Gold Set."""

from __future__ import annotations

import gzip
import hashlib
import json
import statistics
import sys
import time
from collections import defaultdict
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Iterator

BACKEND_ROOT = Path(__file__).resolve().parents[2]
PROJECT_ROOT = BACKEND_ROOT.parent
GOLD_PATH = PROJECT_ROOT / "reports" / "rag_integration_audit" / "retrieval_benchmark" / "gold_set_repair" / "proposed_gold_set.json"
SNAPSHOT_PATH = BACKEND_ROOT / "data" / "retrieval" / "knowledge_snapshot.jsonl.gz"
OUT_DIR = PROJECT_ROOT / "reports" / "rag_integration_audit" / "retrieval_benchmark"

sys.path.insert(0, str(BACKEND_ROOT))
from app.knowledge.retrieval import LocalKnowledgeRetriever, RetrievalMethod  # noqa: E402


def load_records(path: Path) -> Iterator[dict[str, Any]]:
    with gzip.open(path, "rt", encoding="utf-8") as stream:
        for line_number, line in enumerate(stream, 1):
            if not line.strip():
                raise ValueError(f"Blank JSONL row in snapshot at line {line_number}.")
            yield json.loads(line)


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def measure(retriever: LocalKnowledgeRetriever, gold: dict[str, Any]) -> tuple[dict, dict]:
    groups = gold["groups"]
    details: dict[str, dict[str, list[dict]]] = defaultdict(lambda: defaultdict(list))
    metrics: dict[str, dict[str, Any]] = {}
    for method in (RetrievalMethod.BM25, RetrievalMethod.LEXICAL_COVERAGE):
        for group_name, questions in groups.items():
            group_records: list[dict] = []
            answerable: list[dict] = []
            abstention_candidates: list[int] = []
            for question in questions:
                started = time.perf_counter()
                page = retriever.search(question["question"], method=method, top_k=10)
                elapsed_ms = (time.perf_counter() - started) * 1000.0
                expected = set(question.get("evidence_ids", []))
                ranked_ids = [hit.passage_id for hit in page.hits]
                relevant_ranks = [i + 1 for i, passage_id in enumerate(ranked_ids) if passage_id in expected]
                first_rank = min(relevant_ranks) if relevant_ranks else None
                gold_candidates = retriever.candidate_matches(question["question"], expected)
                candidate_recall = len(gold_candidates) / len(expected) if expected else None
                if expected:
                    answerable.append({
                        "candidate_recall": candidate_recall,
                        "recall_5": len(expected.intersection(ranked_ids[:5])) / len(expected),
                        "recall_10": len(expected.intersection(ranked_ids[:10])) / len(expected),
                        "precision_5": len(expected.intersection(ranked_ids[:5])) / 5.0,
                        "mrr": 1.0 / first_rank if first_rank else 0.0,
                        "no_correct_hit": first_rank is None,
                    })
                else:
                    abstention_candidates.append(page.candidate_count)

                hit_data = []
                for hit in page.hits:
                    hit_data.append({
                        "passage_id": hit.passage_id,
                        "passage_key": hit.passage_key,
                        "passage_type": hit.passage_type,
                        "source_work": hit.source_work,
                        "source_edition": hit.source_edition,
                        "locator": hit.locator,
                        "quran_metadata": hit.quran_metadata,
                        "quran_surah": hit.quran_surah,
                        "hadith_metadata": hit.hadith_metadata,
                        "hadith_assessments": list(hit.hadith_assessments),
                        "content_sha256": hit.content_sha256,
                        "score": hit.score,
                        "matched_query_terms": list(hit.matched_query_terms),
                        "original_text_excerpt": hit.original_text[:360],
                    })
                group_records.append({
                    "question_id": question["id"],
                    "question": question["question"],
                    "type": question["type"],
                    "domain": question["domain"],
                    "expected_action": question["expected_action"],
                    "expected_evidence_ids": sorted(expected),
                    "candidate_count": page.candidate_count,
                    "gold_evidence_in_candidate_set": sorted(gold_candidates),
                    "candidate_recall": candidate_recall,
                    "candidate_generation_misses": sorted(expected.difference(gold_candidates)),
                    "top_10": hit_data,
                    "first_relevant_rank": first_rank,
                    "latency_ms": round(elapsed_ms, 4),
                })
            details[method.value][group_name] = group_records
            if answerable:
                metrics.setdefault(method.value, {})[group_name] = {
                    "questions": len(questions),
                    "answerable_questions": len(answerable),
                    "candidate_recall": round(statistics.mean(x["candidate_recall"] for x in answerable), 4),
                    "recall_at_5": round(statistics.mean(x["recall_5"] for x in answerable), 4),
                    "recall_at_10": round(statistics.mean(x["recall_10"] for x in answerable), 4),
                    "precision_at_5": round(statistics.mean(x["precision_5"] for x in answerable), 4),
                    "mrr": round(statistics.mean(x["mrr"] for x in answerable), 4),
                    "questions_without_correct_hit": sum(x["no_correct_hit"] for x in answerable),
                    "questions_with_candidate_generation_miss": sum(x["candidate_recall"] < 1.0 for x in answerable),
                    "mean_latency_ms": round(statistics.mean(x["latency_ms"] for x in group_records), 4),
                    "p50_latency_ms": round(statistics.median(x["latency_ms"] for x in group_records), 4),
                    "mean_candidate_count": round(statistics.mean(x["candidate_count"] for x in group_records), 2),
                }
            else:
                metrics.setdefault(method.value, {})[group_name] = {
                    "questions": len(questions),
                    "answerable_questions": 0,
                    "retrieval_metrics": None,
                    "mean_candidates_returned": round(statistics.mean(abstention_candidates), 2),
                    "questions_with_any_candidates": sum(value > 0 for value in abstention_candidates),
                    "mean_latency_ms": round(statistics.mean(x["latency_ms"] for x in group_records), 4),
                    "interpretation": "No gold passages are assigned by design; candidate presence is not a false-positive label and abstention policy is outside this Retrieval-only stage.",
                }
    return details, metrics


def main() -> int:
    if not SNAPSHOT_PATH.is_file():
        raise SystemExit(f"Local snapshot missing: {SNAPSHOT_PATH}")
    gold = json.loads(GOLD_PATH.read_text(encoding="utf-8"))
    if gold.get("status") != "technically_validated_for_local_retrieval_not_frozen":
        raise SystemExit("Gold Set is not the currently validated candidate; refusing to benchmark.")
    load_started = time.perf_counter()
    retriever = LocalKnowledgeRetriever(load_records(SNAPSHOT_PATH))
    build_seconds = time.perf_counter() - load_started
    if retriever.document_count != 44421:
        retriever.close()
        raise SystemExit(f"Expected 44,421 indexed documents; got {retriever.document_count}.")
    gold_ids = {
        passage_id
        for group in gold["groups"].values()
        for question in group
        for passage_id in question.get("evidence_ids", [])
    }
    missing_gold = gold_ids.difference(retriever.passage_ids)
    if missing_gold:
        retriever.close()
        raise SystemExit(f"Gold evidence is missing from the local corpus ({len(missing_gold)} IDs); benchmark stopped.")
    try:
        detail, metrics = measure(retriever, gold)
    finally:
        retriever.close()

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    result_path = OUT_DIR / "local_retrieval_results.json"
    metric_path = OUT_DIR / "local_retrieval_metrics.json"
    result_doc = {
        "run_at_utc": datetime.now(timezone.utc).isoformat(),
        "snapshot_path": str(SNAPSHOT_PATH.relative_to(PROJECT_ROOT)),
        "snapshot_sha256": sha256_file(SNAPSHOT_PATH),
        "gold_set_sha256": sha256_file(GOLD_PATH),
        "gold_set_status": gold["status"],
        "corpus_passages": 44421,
        "methods": ["bm25", "lexical_coverage"],
        "groups": detail,
        "read_only_cloud": True,
    }
    metric_doc = {
        "run_at_utc": result_doc["run_at_utc"],
        "snapshot_path": result_doc["snapshot_path"],
        "snapshot_sha256": result_doc["snapshot_sha256"],
        "gold_set_sha256": result_doc["gold_set_sha256"],
        "gold_set_status": gold["status"],
        "index_build_seconds": round(build_seconds, 3),
        "methods": metrics,
        "metric_definitions": {
            "recall_at_k": "relevant expected passage IDs retrieved within top k divided by number of expected IDs",
            "precision_at_5": "relevant expected passage IDs within top 5 divided by 5",
            "mrr": "reciprocal rank of the first expected passage; averaged over answerable questions",
            "latency": "local query execution time only; excludes snapshot download and index build",
        },
        "read_only_cloud": True,
    }
    result_path.write_text(json.dumps(result_doc, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    metric_path.write_text(json.dumps(metric_doc, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"corpus_passages": 44421, "index_build_seconds": round(build_seconds, 3),
                      "metrics": metrics, "results_file": str(result_path.relative_to(PROJECT_ROOT)),
                      "metrics_file": str(metric_path.relative_to(PROJECT_ROOT))}, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
