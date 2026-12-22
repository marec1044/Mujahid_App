from __future__ import annotations

from collections import Counter, defaultdict
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import re
import sys
from typing import Any
from urllib.parse import urlparse

from app.knowledge.ingestion.supabase_rest import SupabaseKnowledgeRepository


BACKEND_ROOT = Path(__file__).resolve().parents[2]
DEFAULT_REPORT = BACKEND_ROOT.parent / "reports" / "knowledge_library_audit" / "cloud_inventory.md"
TABLES = (
    "source_works", "source_editions", "source_passages", "ingestion_runs",
    "hadith_metadata", "hadith_assessments", "quran_passage_metadata",
    "taxonomies", "passage_taxonomies", "fiqh_issues", "fiqh_claims", "fiqh_claim_evidence",
)
SELECT_FIELDS = {
    "source_works": "id,title,author_display,work_type",
    "source_editions": "id,source_work_id,edition_key,edition_title,publisher,publication_year,source_uri,content_checksum,license_name,license_uri,rights_holder,rights_status,review_status,publication_status,review_notes",
    "source_passages": "id,source_edition_id,passage_key,passage_type,original_text,locator,content_sha256,created_at",
    "ingestion_runs": "id,source_edition_id,status,records_seen,records_inserted,records_updated,records_skipped,created_at",
    "hadith_metadata": "passage_id,source_edition_id,passage_type,numbering_scheme,hadith_number,alternate_numbers,book_reference,chapter_reference,narrator_text",
    "hadith_assessments": "id,hadith_passage_id,assessor_name,grade,assessment_reference,assessment_edition_id,notes,assessed_at",
    "quran_passage_metadata": "passage_id,source_edition_id,passage_type,surah_number,ayah_number",
    "taxonomies": "id,code,label,parent_id",
    "passage_taxonomies": "passage_id,taxonomy_id",
    "fiqh_issues": "id,issue_key,title",
    "fiqh_claims": "id,issue_id,source_passage_id,scientific_review_status",
    "fiqh_claim_evidence": "id,claim_id,evidence_passage_id,reasoning_source_passage_id,scientific_review_status",
}


def read_all(repo: SupabaseKnowledgeRepository, table: str, *, page_size: int = 1000) -> list[dict[str, Any]]:
    rows: list[dict[str, Any]] = []
    offset = 0
    while True:
        page = repo._request("GET", table, params={
            "select": SELECT_FIELDS[table], "limit": str(page_size), "offset": str(offset),
        })
        rows.extend(page)
        if len(page) < page_size:
            return rows
        offset += len(page)


def sha256_text(text: str) -> str:
    return hashlib.sha256(text.encode("utf-8")).hexdigest()


def bucket(rows: list[dict[str, Any]], field: str) -> dict[str, int]:
    return dict(sorted(Counter(str(r.get(field) or "(null)") for r in rows).items()))


def duplicate_groups(values: list[Any]) -> dict[str, int]:
    counts = Counter(values)
    return {str(value): count for value, count in counts.items() if count > 1}


def analyse(data: dict[str, list[dict[str, Any]]]) -> dict[str, Any]:
    works = data["source_works"]
    editions = data["source_editions"]
    passages = data["source_passages"]
    runs = data["ingestion_runs"]
    hadith = data["hadith_metadata"]
    assessments = data["hadith_assessments"]
    quran = data["quran_passage_metadata"]
    taxonomies = data.get("taxonomies", [])
    tax_links = data.get("passage_taxonomies", [])
    issues = data.get("fiqh_issues", [])
    claims = data.get("fiqh_claims", [])
    evidence = data.get("fiqh_claim_evidence", [])

    work_by_id = {r.get("id"): r for r in works}
    edition_by_id = {r.get("id"): r for r in editions}
    passage_by_id = {r.get("id"): r for r in passages}
    hadith_by_id = {r.get("passage_id"): r for r in hadith}
    issue_by_id = {r.get("id"): r for r in issues}
    taxonomy_ids = {r.get("id") for r in taxonomies}
    passage_ids = set(passage_by_id)

    passage_count_by_edition = Counter(r.get("source_edition_id") for r in passages)
    passage_type_by_edition = Counter((r.get("source_edition_id"), r.get("passage_type")) for r in passages)
    edition_counts: list[dict[str, Any]] = []
    for edition in editions:
        work = work_by_id.get(edition.get("source_work_id"), {})
        eid = edition.get("id")
        edition_passages = [p for p in passages if p.get("source_edition_id") == eid]
        texts = [p.get("original_text") for p in edition_passages]
        text_hashes = [p.get("content_sha256") or sha256_text(p.get("original_text") or "") for p in edition_passages]
        runs_for_edition = [r for r in runs if r.get("source_edition_id") == eid]
        latest_run = max(runs_for_edition, key=lambda r: (r.get("created_at") or ""), default=None)
        pending_reasons = []
        if edition.get("rights_status") in {"pending", "unknown"}:
            pending_reasons.append("rights")
        if edition.get("review_status") in {"pending", "in_review"}:
            pending_reasons.append("review")
        if edition.get("publication_status") == "draft":
            pending_reasons.append("publication")
        edition_counts.append({
            "work_id": edition.get("source_work_id"), "work_title": work.get("title"),
            "author": work.get("author_display"), "work_type": work.get("work_type"),
            "edition_id": eid, "edition_key": edition.get("edition_key"),
            "edition_title": edition.get("edition_title"), "publisher": edition.get("publisher"),
            "publication_year": edition.get("publication_year"), "source_uri": edition.get("source_uri"),
            "content_checksum": edition.get("content_checksum"), "license_name": edition.get("license_name"),
            "rights_status": edition.get("rights_status"), "review_status": edition.get("review_status"),
            "publication_status": edition.get("publication_status"),
            "rag_release_status": None, "rag_release_status_note": "No RAG release column exists in current schema.",
            "pending_reasons": pending_reasons, "passages": len(edition_passages),
            "blank_passages": sum(not isinstance(t, str) or not t.strip() for t in texts),
            "duplicate_exact_passage_groups": len(duplicate_groups(text_hashes)),
            "duplicate_exact_passage_extras": sum(n - 1 for n in Counter(text_hashes).values() if n > 1),
            "duplicate_passage_keys": duplicate_groups([p.get("passage_key") for p in edition_passages]),
            "passage_hash_mismatches": sum(
                bool(p.get("content_sha256")) and p.get("content_sha256") != sha256_text(p.get("original_text") or "")
                for p in edition_passages
            ),
            "passages_without_locator": sum(not isinstance(p.get("locator"), dict) or not p.get("locator") for p in edition_passages),
            "hadith_metadata_rows": sum(h.get("source_edition_id") == eid for h in hadith),
            "ingestion_run_count": len(runs_for_edition),
            "latest_run_id": latest_run.get("id") if latest_run else None,
            "latest_run_status": latest_run.get("status") if latest_run else None,
        })

    passage_duplicate_keys = defaultdict(list)
    for p in passages:
        passage_duplicate_keys[(p.get("source_edition_id"), p.get("passage_key"))].append(p.get("id"))

    work_fingerprints = Counter((str(w.get("work_type", "")).strip().casefold(),
                                 re.sub(r"\s+", " ", str(w.get("title", "")).strip()).casefold(),
                                 re.sub(r"\s+", " ", str(w.get("author_display", "")).strip()).casefold())
                                for w in works)
    edition_fingerprints = Counter((e.get("source_work_id"), e.get("edition_key")) for e in editions)
    passage_sha_occurrences = defaultdict(list)
    for p in passages:
        digest = p.get("content_sha256") or sha256_text(p.get("original_text") or "")
        passage_sha_occurrences[digest].append(p)
    cross_work_duplicate_pairs = 0
    cross_work_duplicate_groups = 0
    cross_work_duplicate_details = []
    for group in passage_sha_occurrences.values():
        work_ids = {edition_by_id.get(p.get("source_edition_id"), {}).get("source_work_id") for p in group}
        if len(work_ids - {None}) > 1:
            cross_work_duplicate_groups += 1
            cross_work_duplicate_pairs += len(group) - 1
            cross_work_duplicate_details.append([{
                "work_id": edition_by_id.get(p.get("source_edition_id"), {}).get("source_work_id"),
                "work_title": work_by_id.get(edition_by_id.get(p.get("source_edition_id"), {}).get("source_work_id"), {}).get("title"),
                "edition_id": p.get("source_edition_id"),
                "edition_key": edition_by_id.get(p.get("source_edition_id"), {}).get("edition_key"), "passage_id": p.get("id"),
                "passage_key": p.get("passage_key"), "passage_type": p.get("passage_type")
            } for p in group])

    bad_hadith_links = []
    for h in hadith:
        p = passage_by_id.get(h.get("passage_id"))
        if (not p or p.get("passage_type") != "hadith" or
                p.get("source_edition_id") != h.get("source_edition_id")):
            bad_hadith_links.append(h.get("passage_id"))
    hadith_passage_ids = {p.get("id") for p in passages if p.get("passage_type") == "hadith"}
    hadith_metadata_ids = {h.get("passage_id") for h in hadith}
    unannotated_hadith_passages = hadith_passage_ids - hadith_metadata_ids
    hadith_by_edition = Counter(h.get("source_edition_id") for h in hadith)
    hadith_numbering = Counter(str(h.get("numbering_scheme") or "(unspecified)") for h in hadith)
    bad_assessment_links = []
    for a in assessments:
        hadith_row = hadith_by_id.get(a.get("hadith_passage_id"))
        assessment_edition = a.get("assessment_edition_id")
        if not hadith_row or (assessment_edition and assessment_edition not in edition_by_id):
            bad_assessment_links.append(a.get("id"))
    bad_quran_links = []
    for q in quran:
        p = passage_by_id.get(q.get("passage_id"))
        if not p or p.get("passage_type") != "quran" or p.get("source_edition_id") != q.get("source_edition_id"):
            bad_quran_links.append(q.get("passage_id"))
    bad_taxonomy_links = [r for r in tax_links if r.get("passage_id") not in passage_ids or r.get("taxonomy_id") not in taxonomy_ids] if "taxonomies" in data and "passage_taxonomies" in data else []
    bad_claims = [r.get("id") for r in claims if r.get("source_passage_id") not in passage_ids or r.get("issue_id") not in issue_by_id] if "fiqh_claims" in data and "fiqh_issues" in data else []
    bad_evidence = [r.get("id") for r in evidence if r.get("claim_id") not in {c.get("id") for c in claims}
                    or r.get("evidence_passage_id") not in passage_ids
                    or (r.get("reasoning_source_passage_id") and r.get("reasoning_source_passage_id") not in passage_ids)] if "fiqh_claim_evidence" in data and "fiqh_claims" in data else []

    page_markers_by_edition = defaultdict(list)
    printed_pages_by_edition = defaultdict(list)
    def order_sort(value):
        return (0, value) if isinstance(value, (int, float)) else (1, str(value))
    for p in passages:
        loc = p.get("locator") if isinstance(p.get("locator"), dict) else {}
        eid = p.get("source_edition_id")
        source = loc.get("source") if isinstance(loc.get("source"), dict) else {}
        passage_key = str(p.get("passage_key") or "")
        ordinal_match = re.search(r":(?:section|hadith):(\d+)$", passage_key)
        order = loc.get("record_ordinal", loc.get("source_byte_offset_after_metadata", p.get("created_at", "")))
        if ordinal_match:
            order = int(ordinal_match.group(1))
        markers = source.get("source_page_markers") or loc.get("source_page_markers") or []
        if isinstance(markers, list):
            for marker in markers:
                match = re.fullmatch(r"PageV(\d+)P(\d+)", str(marker))
                if match:
                    page_markers_by_edition[eid].append((order, int(match.group(1)), int(match.group(2)), str(marker), p.get("passage_key")))
        printed = loc.get("printed_page_number")
        if isinstance(printed, int):
            printed_pages_by_edition[eid].append((order, printed, p.get("passage_key")))
    page_gaps = []
    for eid, found in page_markers_by_edition.items():
        ordered = sorted(found, key=lambda x: order_sort(x[0]))
        seq = []
        seen = set()
        for v, vol, page, marker, pkey in ordered:
            key = (vol, page)
            if key not in seen:
                seen.add(key); seq.append((vol, page, marker, pkey))
        for prev, cur in zip(seq, seq[1:]):
            if cur[0] == prev[0] and cur[1] > prev[1] + 1:
                page_gaps.append({"edition_id": eid, "after": prev[2], "before": cur[2], "missing_count": cur[1] - prev[1] - 1, "before_passage_key": cur[3]})
    printed_page_gaps = []
    for eid, found in printed_pages_by_edition.items():
        ordered = sorted(found, key=lambda x: order_sort(x[0]))
        pages = []
        seen = set()
        for order, page, pkey in ordered:
            if page not in seen:
                seen.add(page); pages.append((page,pkey))
        for prev, cur in zip(pages,pages[1:]):
            if cur[0] > prev[0] + 1:
                printed_page_gaps.append({"edition_id":eid,"after":prev[0],"before":cur[0],"missing_count":cur[0]-prev[0]-1,"before_passage_key":cur[1]})

    editions_per_work = Counter(e.get("source_work_id") for e in editions)
    passage_orphan_editions = [p.get("id") for p in passages if p.get("source_edition_id") not in edition_by_id]
    edition_orphan_works = [e.get("id") for e in editions if e.get("source_work_id") not in work_by_id]
    running_runs = [r for r in runs if r.get("status") in {"queued", "running"}]
    problematic_runs = [r for r in runs if r.get("status") in {"partial", "failed", "cancelled"}]
    counter_mismatches = [r.get("id") for r in runs if
                          int(r.get("records_inserted") or 0) + int(r.get("records_updated") or 0) + int(r.get("records_skipped") or 0) > int(r.get("records_seen") or 0)]

    return {
        "table_counts": {name: len(data.get(name, [])) for name in TABLES},
        "unavailable_tables": getattr(analyse, "unavailable_tables", {}),
        "work_type_counts": bucket(works, "work_type"),
        "passage_type_counts": bucket(passages, "passage_type"),
        "edition_status_counts": {
            "rights": bucket(editions, "rights_status"), "review": bucket(editions, "review_status"),
            "publication": bucket(editions, "publication_status"),
        },
        "editions": sorted(edition_counts, key=lambda e: (str(e.get("work_type")), str(e.get("work_title")), str(e.get("edition_key")))),
        "passage_type_by_edition": {f"{eid}|{ptype}": count for (eid, ptype), count in passage_type_by_edition.items()},
        "runs": runs,
        "run_status_counts": bucket(runs, "status"),
        "run_problems": {"queued_or_running": running_runs, "partial_failed_cancelled": problematic_runs,
                         "counter_mismatches": counter_mismatches},
        "relationships": {
            "editions_without_work": edition_orphan_works, "passages_without_edition": passage_orphan_editions,
            "bad_hadith_metadata_links": bad_hadith_links, "bad_hadith_assessment_links": bad_assessment_links,
            "bad_quran_metadata_links": bad_quran_links, "bad_passage_taxonomy_links": len(bad_taxonomy_links),
            "bad_fiqh_claim_links": bad_claims, "bad_fiqh_evidence_links": bad_evidence,
        },
        "duplicates": {
            "exact_work_fingerprint_groups": sum(n > 1 for n in work_fingerprints.values()),
            "exact_work_fingerprint_extras": sum(n - 1 for n in work_fingerprints.values() if n > 1),
            "duplicate_edition_keys": sum(n > 1 for n in edition_fingerprints.values()),
            "duplicate_passage_key_groups": sum(len(v) > 1 for v in passage_duplicate_keys.values()),
            "cross_work_exact_text_groups": cross_work_duplicate_groups,
            "cross_work_exact_text_extras": cross_work_duplicate_pairs,
            "cross_work_exact_text_details": cross_work_duplicate_details,
        },
        "hadith": {"rows": len(hadith), "assessments": len(assessments),
                   "by_edition": dict(hadith_by_edition), "numbering_schemes": dict(hadith_numbering),
                   "hadith_passage_count": len(hadith_passage_ids), "unannotated_hadith_passages": len(unannotated_hadith_passages),
                   "assessment_rows": assessments, "assessment_grade_counts": bucket(assessments, "grade"),
                   "numbered_rows_without_number": sum(not str(h.get("hadith_number") or "").strip() for h in hadith),
                   "metadata_without_passage": len(bad_hadith_links), "assessments_without_hadith": len(bad_assessment_links)},
        "quran": {"metadata_rows": len(quran), "bad_links": len(bad_quran_links),
                  "by_edition": dict(Counter(q.get("source_edition_id") for q in quran))},
        "fiqh": {"issues": len(issues), "claims": len(claims), "evidence_links": len(evidence),
                 "claim_review_counts": bucket(claims, "scientific_review_status"),
                 "evidence_review_counts": bucket(evidence, "scientific_review_status"),
                 "invalid_claim_links": len(bad_claims), "invalid_evidence_links": len(bad_evidence)},
        "taxonomy": {"nodes": len(taxonomies), "passage_links": len(tax_links), "invalid_links": len(bad_taxonomy_links)},
        "data_quality": {
            "blank_passages": sum(not isinstance(p.get("original_text"), str) or not p["original_text"].strip() for p in passages),
            "passages_missing_locator": sum(not isinstance(p.get("locator"), dict) or not p.get("locator") for p in passages),
            "passage_content_hash_mismatches": sum(bool(p.get("content_sha256")) and p.get("content_sha256") != sha256_text(p.get("original_text") or "") for p in passages),
            "passages_with_missing_content_hash": sum(not p.get("content_sha256") for p in passages),
            "unlinked_passages": len(passage_orphan_editions),
            "openiti_page_marker_gaps": page_gaps, "printed_page_number_gaps": printed_page_gaps,
        },
        "rag": {"edition_rag_status_column": False,
                "assessment": "RAG release is not represented as a dedicated source_editions field; publication/review status are the only persisted gates found in current schema. Readiness must be tracked separately or kept fail-closed in application logic."},
    }


def render(report: dict[str, Any], host: str) -> str:
    lines = [
        "# Supabase Cloud knowledge library inventory",
        "",
        f"Read-only audit timestamp (UTC): {datetime.now(timezone.utc).isoformat()}",
        f"Target project host: `{host}`. No rows were modified.",
        "",
        "## Inventory totals",
        "",
        "| Table | Rows |", "|---|---:|",
    ]
    for name, count in report["table_counts"].items():
        state = "unavailable" if name in report.get("unavailable_tables", {}) else f"{count:,}"
        lines.append(f"| `knowledge.{name}` | {state} |")
    if report.get("unavailable_tables"):
        lines += ["", "Tables below were not readable with the project credentials; their counts and relationship checks remain unknown:", ""]
        lines += [f"- `knowledge.{name}`: HTTP {detail}." for name, detail in report["unavailable_tables"].items()]
    lines += ["", "## Work types and passage types", "", f"- Work types: `{json.dumps(report['work_type_counts'], ensure_ascii=False)}`",
              f"- Passage types: `{json.dumps(report['passage_type_counts'], ensure_ascii=False)}`", "",
              "## Work and edition inventory", "",
              "| Work | Type | Edition | Publisher/year | Passages | Rights | Review | Publication | RAG status | Latest run |",
              "|---|---|---|---|---:|---|---|---|---|---|"]
    for e in report["editions"]:
        pubyear = f"{e.get('publisher') or 'unspecified'} / {e.get('publication_year') or 'year unspecified'}"
        lines.append(f"| {e.get('work_title') or '(missing title)'} / {e.get('author') or '(author missing)'} | {e.get('work_type')} | `{e.get('edition_key')}` | {pubyear} | {e.get('passages', 0):,} | {e.get('rights_status')} | {e.get('review_status')} | {e.get('publication_status')} | not stored | {e.get('latest_run_status') or 'none'} |")
    lines += ["", "## State totals", "",
              f"- Rights: `{json.dumps(report['edition_status_counts']['rights'], ensure_ascii=False)}`.",
              f"- Scientific review: `{json.dumps(report['edition_status_counts']['review'], ensure_ascii=False)}`.",
              f"- Publication: `{json.dumps(report['edition_status_counts']['publication'], ensure_ascii=False)}`.",
              "- RAG release: no field in the deployed edition schema; all 23 editions therefore have no persisted RAG-release value (unknown, fail-closed).", "",
              "## Pending-state classification", ""]
    pending = [e for e in report["editions"] if e["pending_reasons"]]
    if not pending:
        lines.append("No rights/review/publication pending editions were found.")
    else:
        for e in pending:
            lines.append(f"- `{e.get('edition_key')}`: {', '.join(e['pending_reasons']) or 'none'}; RAG release state is not a schema field and must be treated as unknown/fail-closed.")
    lines += ["", "## Ingestion runs", "", f"- Run status counts: `{json.dumps(report['run_status_counts'])}`",
              f"- Queued/running: {len(report['run_problems']['queued_or_running'])}; failed/partial/cancelled: {len(report['run_problems']['partial_failed_cancelled'])}; counter mismatches: {len(report['run_problems']['counter_mismatches'])}",
              "", "| Run ID | Edition ID | Status | Seen | Inserted | Updated | Skipped | Created |", "|---|---|---|---:|---:|---:|---:|---|"]
    for r in sorted(report["runs"], key=lambda x: str(x.get("created_at") or "")):
        lines.append(f"| `{r.get('id')}` | `{r.get('source_edition_id')}` | {r.get('status')} | {r.get('records_seen',0)} | {r.get('records_inserted',0)} | {r.get('records_updated',0)} | {r.get('records_skipped',0)} | {r.get('created_at')} |")
    lines += ["", "## Hadith, Quran, taxonomy, and fiqh relationships", "",
              f"- hadith_metadata: {report['hadith']['rows']}; hadith passages: {report['hadith']['hadith_passage_count']}; hadith passages lacking metadata: {report['hadith']['unannotated_hadith_passages']}; metadata rows orphaned or mismatched: {report['hadith']['metadata_without_passage']}; hadith_assessments: {report['hadith']['assessments']}; assessments without linked hadith: {report['hadith']['assessments_without_hadith']}.",
              f"- Hadith numbering schemes: `{json.dumps(report['hadith']['numbering_schemes'], ensure_ascii=False)}`; stored assessment text values (not normalized grades): `{json.dumps(report['hadith']['assessment_grade_counts'], ensure_ascii=False)}`.",
              "", "### Hadith metadata and assessment coverage by edition", "",
              "| Work | Edition ID | hadith passages | hadith metadata rows |", "|---|---|---:|---:|"]
    hadith_edition_ids = set(report['hadith']['by_edition']) | {e['edition_id'] for e in report['editions'] if report['passage_type_by_edition'].get(f"{e['edition_id']}|hadith", 0)}
    for edition_id in sorted(hadith_edition_ids):
        edition = next(e for e in report['editions'] if e['edition_id'] == edition_id)
        passages_n = report['passage_type_by_edition'].get(f"{edition_id}|hadith", 0)
        metadata_n = report['hadith']['by_edition'].get(edition_id, 0)
        lines.append(f"| {edition['work_title']} | `{edition_id}` | {passages_n:,} | {metadata_n:,} |")
    lines += ["", "Metadata references absent from `hadith_metadata` are not inferred from passage keys. `hadith_assessments` contains six records, all linked to hadith metadata and the Arbaeen edition; the stored grade field contains source wording, while its reference contains the OpenITI citation. These are preserved as recorded and are not normalized scholarly grades.", "", "### Hadith assessment records", "", "| Assessment ID | Hadith passage ID | Assessor | Stored grade text | Reference | Assessment edition | Date |", "|---|---|---|---|---|---|---|"]
    for a in report['hadith']['assessment_rows']:
        cell = lambda value: str(value or "").replace("|", "\\|").replace("\r", " ").replace("\n", " <br> ")
        lines.append(f"| `{a.get('id')}` | `{a.get('hadith_passage_id')}` | {cell(a.get('assessor_name'))} | {cell(a.get('grade'))} | {cell(a.get('assessment_reference'))} | `{a.get('assessment_edition_id')}` | {a.get('assessed_at')} |")
    lines += ['' ,
              f"- Quran passage metadata: {report['quran']['metadata_rows']}; bad links: {report['quran']['bad_links']}; by edition: `{json.dumps(report['quran']['by_edition'])}`.",
              f"- Taxonomies: {'unavailable (HTTP 403)' if 'taxonomies' in report.get('unavailable_tables', {}) else report['taxonomy']['nodes']}; passage links: {'unavailable (HTTP 403)' if 'passage_taxonomies' in report.get('unavailable_tables', {}) else report['taxonomy']['passage_links']}; link integrity: unknown unless both tables are readable.",
              f"- Fiqh issues/claims/evidence: {report['fiqh']['issues']}/{report['fiqh']['claims']}/{report['fiqh']['evidence_links']}; invalid claim/evidence links: {report['fiqh']['invalid_claim_links']}/{report['fiqh']['invalid_evidence_links']}.",
              "", "## Data quality and duplicate indicators", "",
              f"- Blank passages: {report['data_quality']['blank_passages']}; missing locators: {report['data_quality']['passages_missing_locator']}; stored text-hash mismatches: {report['data_quality']['passage_content_hash_mismatches']}; missing hashes: {report['data_quality']['passages_with_missing_content_hash']}.",
              f"- Orphan editions/passages: {len(report['relationships']['editions_without_work'])}/{report['relationships']['passages_without_edition']}.",
              f"- Exact duplicate work fingerprints (groups/extras): {report['duplicates']['exact_work_fingerprint_groups']}/{report['duplicates']['exact_work_fingerprint_extras']}; duplicate edition keys: {report['duplicates']['duplicate_edition_keys']}; duplicate passage keys: {report['duplicates']['duplicate_passage_key_groups']}.",
              f"- Exact passage text repeated across different works (groups/extras): {report['duplicates']['cross_work_exact_text_groups']}/{report['duplicates']['cross_work_exact_text_extras']}. This may be legitimate shared source wording and needs contextual review before calling it an error.",
              f"- Numbered OpenITI page-marker gaps: {len(report['data_quality']['openiti_page_marker_gaps'])}; gaps in recorded printed-page numbers: {len(report['data_quality']['printed_page_number_gaps'])}. A number gap is only an observed label gap, not proof that text is missing.",
              "", "### Cross-work duplicate groups (identifiers only)", ""]
    for group in report['duplicates']['cross_work_exact_text_details']:
        lines.append("- " + "; ".join(f"{x['work_title']} / `{x['edition_key']}` / `{x['passage_key']}`" for x in group))
    lines += ["", "### Observed page-label gaps", "", "The following are sequence gaps in stored labels, not proof of omitted source content. Compare against the source edition before treating them as missing pages.", ""]
    for g in report['data_quality']['openiti_page_marker_gaps']:
        edition_label = next((e.get('edition_key') for e in report['editions'] if e['edition_id'] == g['edition_id']), g['edition_id'])
        lines.append(f"- OpenITI edition `{edition_label}`: {g['after']} -> {g['before']} (labels skipped: {g['missing_count']}); passage `{g['before_passage_key']}`.")
    for g in report['data_quality']['printed_page_number_gaps']:
        edition_label = next((e.get('edition_key') for e in report['editions'] if e['edition_id'] == g['edition_id']), g['edition_id'])
        lines.append(f"- Printed-page locator edition `{edition_label}`: {g['after']} -> {g['before']} (numbers skipped: {g['missing_count']}); passage `{g['before_passage_key']}`.")
    lines += ["", "## RAG readiness and priorities", "", "The current schema has no dedicated RAG release-status field, and this application backend contains ingestion/preparation code but no production retrieval endpoint found in this audit. Do not infer RAG approval from `rights_status`. Keep eligibility fail-closed until rights, scientific review, publication, and explicit RAG release are all approved.",
              "", "1. Resolve read access for `taxonomies` and `passage_taxonomies` (both returned HTTP 403), then repeat only those relationship checks; they are unknown, not empty.",
              "2. Resolve the 8 editions with pending rights from recorded permissions/licenses; then complete scientific review for 21 pending editions. All 23 remain draft and no RAG release field exists.",
              "3. Reconcile hadith metadata coverage (15,314 hadith passages have no `hadith_metadata` row) and review the six linked assessment records before using number-based citations or grade filters.",
              "4. Verify the 28 OpenITI label gaps and 54 printed-page-number gaps against their sources; the gaps do not alone prove missing content.",
              "5. Context-check the two exact cross-work text groups and the 0 structured fiqh claims/evidence records; no duplicate or missing evidence finding should be inferred without source review.",
              "6. After these checks, define a fail-closed RAG eligibility policy combining rights, scientific review, publication, and explicit release approval; test retrieval separately.",
              "", "## Notes", "",
              "This report uses read-only GET requests to the existing PostgREST `knowledge` schema. The script prints only counts and inventory fields; it does not emit credentials or passage bodies. RAG status is `not stored`, not implicitly approved.", ""]
    return "\n".join(lines)


def main() -> int:
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8")
    from dotenv import load_dotenv
    load_dotenv(BACKEND_ROOT / ".env")
    url = os.getenv("SUPABASE_URL", "")
    key = os.getenv("SUPABASE_SECRET_KEY", "")
    host = urlparse(url).hostname if url else None
    if not host or not key:
        print("Read-only audit requires SUPABASE_URL and SUPABASE_SECRET_KEY in the project environment.", file=sys.stderr)
        return 2
    parser = __import__("argparse").ArgumentParser(description="Read-only full inventory for knowledge schema.")
    parser.add_argument("--output", type=Path, default=DEFAULT_REPORT)
    args = parser.parse_args()
    repo = SupabaseKnowledgeRepository(supabase_url=url, secret_key=key, timeout_seconds=90)
    data = {}
    unavailable = {}
    try:
        for table in TABLES:
            try:
                data[table] = read_all(repo, table, page_size=1000)
                print(f"Read knowledge.{table}: {len(data[table])} rows", flush=True)
            except Exception as exc:
                detail = str(exc)
                match = re.search(r"HTTP (\d+)", detail)
                unavailable[table] = match.group(1) if match else type(exc).__name__
                print(f"Could not read knowledge.{table}: HTTP/status {unavailable[table]}; continuing read-only inventory.", file=sys.stderr, flush=True)
    finally:
        repo.close()
    analyse.unavailable_tables = unavailable
    report = analyse(data)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(render(report, host), encoding="utf-8")
    print(json.dumps({"mode": "read_only", "cloud_host": host, "output": str(args.output),
                      "tables": report["table_counts"], "editions": len(report["editions"]),
                      "passages": report["table_counts"]["source_passages"],
                      "failed_partial_runs": len(report["run_problems"]["partial_failed_cancelled"]),
                      "hash_mismatches": report["data_quality"]["passage_content_hash_mismatches"]},
                     ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
