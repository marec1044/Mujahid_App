"""Run deterministic ranking ablations over the existing local FTS5 snapshot."""
from __future__ import annotations

import gzip
import hashlib
import json
import statistics
import sys
import time
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Iterator

BACKEND_ROOT = Path(__file__).resolve().parents[2]
PROJECT_ROOT = BACKEND_ROOT.parent
BENCH_DIR = PROJECT_ROOT / "reports" / "rag_integration_audit" / "retrieval_benchmark"
GOLD_PATH = BENCH_DIR / "gold_set_repair" / "proposed_gold_set.json"
SNAPSHOT_PATH = BACKEND_ROOT / "data" / "retrieval" / "knowledge_snapshot.jsonl.gz"
RESULTS_PATH = BENCH_DIR / "local_ranking_ablation_results.json"
METRICS_PATH = BENCH_DIR / "local_ranking_ablation_metrics.json"
VARIANTS = (
    "bm25_base", "bm25_body_heavy", "bm25_locator_heavy", "bm25_meta_heavy",
    "coverage_common_suppressed", "phrase_boost", "hybrid_rrf", "hybrid_rrf_phrase",
    "hybrid_rrf_topic", "combined",
)

sys.path.insert(0, str(BACKEND_ROOT))
from app.knowledge.retrieval import LocalKnowledgeRetriever  # noqa: E402


def digest(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def records() -> Iterator[dict[str, Any]]:
    with gzip.open(SNAPSHOT_PATH, "rt", encoding="utf-8") as stream:
        for number, line in enumerate(stream, 1):
            if not line.strip():
                raise ValueError(f"Blank snapshot record at line {number}")
            yield json.loads(line)


def main() -> int:
    if not SNAPSHOT_PATH.is_file() or not GOLD_PATH.is_file():
        raise SystemExit("Required local snapshot or current Gold Set file is missing.")
    gold = json.loads(GOLD_PATH.read_text(encoding="utf-8"))
    if gold.get("status") != "technically_validated_for_local_retrieval_not_frozen":
        raise SystemExit("Gold Set status changed; refusing to benchmark a different candidate.")
    started = time.perf_counter()
    retriever = LocalKnowledgeRetriever(records())
    build_seconds = time.perf_counter() - started
    if retriever.document_count != 44421:
        retriever.close()
        raise SystemExit(f"Expected 44,421 passages; found {retriever.document_count}.")
    gold_ids = {pid for questions in gold["groups"].values() for q in questions
                for pid in q.get("evidence_ids", [])}
    if gold_ids - retriever.passage_ids:
        retriever.close()
        raise SystemExit(f"{len(gold_ids - retriever.passage_ids)} gold IDs absent from snapshot.")

    all_details: dict[str, dict[str, list[dict[str, Any]]]] = {v: {} for v in VARIANTS}
    metrics: dict[str, dict[str, Any]] = {v: {} for v in VARIANTS}
    try:
        for group_name, questions in gold["groups"].items():
            for variant in VARIANTS:
                all_details[variant][group_name] = []
            for question in questions:
                expected = set(question.get("evidence_ids", []))
                candidate_ids = retriever.candidate_matches(question["question"], expected) if expected else set()
                recall = len(candidate_ids) / len(expected) if expected else None
                # Build the shared candidate/term cache outside the measured
                # reranking loop so each variant reports comparable warm rerank time.
                retriever.rank_ablation(question["question"], variant="bm25_base", top_k=10)
                for variant in VARIANTS:
                    t0 = time.perf_counter()
                    page = retriever.rank_ablation(question["question"], variant=variant, top_k=10)
                    elapsed = (time.perf_counter() - t0) * 1000
                    ranked = [hit.passage_id for hit in page.hits]
                    ranks = [i + 1 for i, pid in enumerate(ranked) if pid in expected]
                    top = [{
                        "passage_id": hit.passage_id, "passage_key": hit.passage_key,
                        "work_title": hit.source_work.get("title"), "work_type": hit.source_work.get("work_type"),
                        "edition_key": hit.source_edition.get("edition_key"), "locator": hit.locator,
                        "score": hit.score, "is_expected": hit.passage_id in expected,
                        "excerpt": hit.original_text[:300],
                    } for hit in page.hits]
                    all_details[variant][group_name].append({
                        "question_id": question["id"], "question": question["question"],
                        "type": question["type"], "domain": question["domain"],
                        "expected_action": question["expected_action"], "expected_evidence_ids": sorted(expected),
                        "candidate_count": page.candidate_count, "candidate_recall": recall,
                        "top_10": top, "first_relevant_rank": min(ranks) if ranks else None,
                        "latency_ms": round(elapsed, 4),
                    })
            for variant in VARIANTS:
                details = all_details[variant][group_name]
                answerable = [item for item in details if item["expected_evidence_ids"]]
                if answerable:
                    metric = {}
                    for metric_key, field in (("candidate_recall", "candidate_recall"), ("recall_at_5", None),
                                              ("recall_at_10", None), ("precision_at_5", None), ("mrr", None)):
                        if field:
                            metric[metric_key] = round(statistics.mean(item[field] or 0 for item in answerable), 4)
                    for k, field in ((5, "recall_at_5"), (10, "recall_at_10")):
                        metric[field] = round(statistics.mean(
                            len(set(item["expected_evidence_ids"]) & {hit["passage_id"] for hit in item["top_10"][:k]}) /
                            len(item["expected_evidence_ids"]) for item in answerable), 4)
                    metric["precision_at_5"] = round(statistics.mean(
                        len(set(item["expected_evidence_ids"]) & {hit["passage_id"] for hit in item["top_10"][:5]}) / 5
                        for item in answerable), 4)
                    metric["mrr"] = round(statistics.mean(
                        1 / item["first_relevant_rank"] if item["first_relevant_rank"] else 0 for item in answerable), 4)
                    metric.update({
                        "questions": len(details), "answerable_questions": len(answerable),
                        "questions_without_correct_hit": sum(item["first_relevant_rank"] is None for item in answerable),
                        "mean_latency_ms": round(statistics.mean(item["latency_ms"] for item in details), 4),
                        "mean_candidate_count": round(statistics.mean(item["candidate_count"] for item in details), 2),
                    })
                else:
                    metric = {
                        "questions": len(details), "answerable_questions": 0, "retrieval_metrics": None,
                        "questions_with_any_candidates": sum(item["candidate_count"] > 0 for item in details),
                        "mean_candidate_count": round(statistics.mean(item["candidate_count"] for item in details), 2),
                        "interpretation": "No gold refs exist by design; candidate presence is diagnostic, not a false-positive judgment.",
                    }
                metrics[variant][group_name] = metric
    finally:
        retriever.close()

    common = {
        "run_at_utc": datetime.now(timezone.utc).isoformat(),
        "snapshot_sha256": digest(SNAPSHOT_PATH), "gold_set_sha256": digest(GOLD_PATH),
        "gold_set_status": gold["status"], "corpus_passages": 44421,
        "candidate_generation": "unchanged FTS5 OR-term candidate set from current local retriever",
        "variants": list(VARIANTS), "index_build_seconds": round(build_seconds, 3),
        "local_only": True, "cloud_reads_or_writes": False,
    }
    RESULTS_PATH.write_text(json.dumps({**common, "groups": all_details}, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    METRICS_PATH.write_text(json.dumps({**common, "metrics": metrics}, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({**common, "metrics": metrics, "results_file": str(RESULTS_PATH.relative_to(PROJECT_ROOT)),
                      "metrics_file": str(METRICS_PATH.relative_to(PROJECT_ROOT))}, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
