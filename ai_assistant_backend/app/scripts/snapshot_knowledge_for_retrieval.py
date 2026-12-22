"""Read-only download of published knowledge rows for local Retrieval experiments."""

from __future__ import annotations

import gzip
import hashlib
import json
import os
import sys
import tempfile
from collections import Counter, defaultdict
from datetime import datetime, timezone
from pathlib import Path
from urllib.parse import urlparse

from dotenv import load_dotenv

BACKEND_ROOT = Path(__file__).resolve().parents[2]
PROJECT_ROOT = BACKEND_ROOT.parent
DEFAULT_OUTPUT = BACKEND_ROOT / "data" / "retrieval" / "knowledge_snapshot.jsonl.gz"
EXPECTED_HOST = "lscfoklywbsypngrjkkn.supabase.co"
PAGE_SIZE = 1000

sys.path.insert(0, str(BACKEND_ROOT))
from app.knowledge.ingestion.supabase_rest import SupabaseKnowledgeRepository  # noqa: E402


def read_all(repo: SupabaseKnowledgeRepository, table: str, select: str, order: str,
             filters: dict[str, str] | None = None) -> list[dict]:
    rows: list[dict] = []
    offset = 0
    while True:
        params = {"select": select, "order": order, "limit": str(PAGE_SIZE), "offset": str(offset)}
        params.update(filters or {})
        page = repo._request("GET", table, params=params)
        rows.extend(page)
        if len(page) < PAGE_SIZE:
            return rows
        offset += PAGE_SIZE


def chunks(values: list[str], size: int = 35):
    for i in range(0, len(values), size):
        yield values[i : i + size]


def write_snapshot(repo: SupabaseKnowledgeRepository, output: Path) -> dict:
    editions = read_all(
        repo,
        "source_editions",
        "id,source_work_id,edition_key,edition_title,publisher,editor_or_verifier,publication_year,source_uri,license_name,license_uri,rights_status,review_status,publication_status",
        "id.asc",
    )
    eligible = [
        row for row in editions
        if (row.get("rights_status"), row.get("review_status"), row.get("publication_status"))
        == ("approved", "approved", "published")
    ]
    if len(editions) != 23 or len(eligible) != 23:
        raise RuntimeError(
            f"Expected all 23 current editions to be approved and published; observed {len(editions)} editions, {len(eligible)} eligible."
        )
    edition_map = {row["id"]: row for row in eligible}
    edition_ids = sorted(edition_map)
    works = read_all(
        repo, "source_works", "id,title,original_title,author_display,language_code,work_type", "id.asc"
    )
    if len(works) != 23:
        raise RuntimeError(f"Expected 23 source works, observed {len(works)}.")
    work_map = {row["id"]: row for row in works}

    passages: list[dict] = []
    for batch in chunks(edition_ids):
        passages.extend(read_all(
            repo,
            "source_passages",
            "id,source_edition_id,passage_key,passage_type,language_code,original_text,locator,content_sha256",
            "id.asc",
            {"source_edition_id": f"in.({','.join(batch)})"},
        ))
    if len(passages) != 44421:
        raise RuntimeError(f"Expected 44,421 passages across the 23 eligible editions; observed {len(passages)}.")
    if len({row["id"] for row in passages}) != len(passages):
        raise RuntimeError("Duplicate passage UUID encountered while paging Cloud results.")
    if any(row.get("source_edition_id") not in edition_map for row in passages):
        raise RuntimeError("A fetched passage points outside the approved published edition set.")
    if any(not (row.get("original_text") or "").strip() for row in passages):
        raise RuntimeError("A blank original_text row was returned; snapshot aborted without output replacement.")

    passage_ids = [row["id"] for row in passages]
    quran_metadata: dict[str, dict] = {}
    hadith_metadata: dict[str, dict] = {}
    assessments: dict[str, list[dict]] = defaultdict(list)
    edition_filter = {"source_edition_id": f"in.({','.join(edition_ids)})"}
    quran_metadata = {
        row["passage_id"]: row for row in read_all(
            repo, "quran_passage_metadata",
            "passage_id,source_edition_id,passage_type,surah_number,ayah_number",
            "passage_id.asc", edition_filter,
        )
    }
    hadith_metadata = {
        row["passage_id"]: row for row in read_all(
            repo, "hadith_metadata",
            "passage_id,source_edition_id,passage_type,numbering_scheme,hadith_number,alternate_numbers,book_reference,chapter_reference,narrator_text",
            "passage_id.asc", edition_filter,
        )
    }
    for row in read_all(
        repo, "hadith_assessments",
        "id,hadith_passage_id,assessor_name,grade,assessment_reference,assessment_edition_id,notes,assessed_at",
        "id.asc",
    ):
        if row["hadith_passage_id"] in passage_ids:
            assessments[row["hadith_passage_id"]].append(row)

    surahs = read_all(
        repo, "quran_surahs",
        "surah_number,name_arabic,name_transliteration,ayah_count,revelation_type,revelation_order",
        "surah_number.asc",
    )
    surah_map = {row["surah_number"]: row for row in surahs}
    counts = Counter(row.get("passage_type") for row in passages)
    id_by_passage = {row["id"]: row for row in passages}
    if any(pid not in id_by_passage or id_by_passage[pid]["source_edition_id"] != meta["source_edition_id"]
           for pid, meta in [*quran_metadata.items(), *hadith_metadata.items()]):
        raise RuntimeError("Specialized metadata has a missing or edition-mismatched passage link.")

    output.parent.mkdir(parents=True, exist_ok=True)
    if output.exists():
        raise FileExistsError(f"Refusing to overwrite existing local snapshot: {output}")
    tmp = output.with_suffix(output.suffix + ".tmp")
    try:
        with tmp.open("wb") as raw, gzip.GzipFile(fileobj=raw, mode="wb", mtime=0) as gz:
            for passage in passages:
                edition = edition_map[passage["source_edition_id"]]
                work = work_map.get(edition["source_work_id"])
                if work is None:
                    raise RuntimeError(f"Missing source work for edition {edition['id']}.")
                quran = quran_metadata.get(passage["id"])
                hadith = hadith_metadata.get(passage["id"])
                record = {
                    "passage": passage,
                    "edition": edition,
                    "work": work,
                    "quran_metadata": quran,
                    "quran_surah": surah_map.get(quran["surah_number"]) if quran else None,
                    "hadith_metadata": hadith,
                    "hadith_assessments": assessments.get(passage["id"], []),
                }
                gz.write((json.dumps(record, ensure_ascii=False, separators=(",", ":")) + "\n").encode("utf-8"))
        tmp.replace(output)
    except Exception:
        tmp.unlink(missing_ok=True)
        raise

    digest = hashlib.sha256(output.read_bytes()).hexdigest()
    return {
        "snapshot_file": str(output.relative_to(PROJECT_ROOT)),
        "snapshot_sha256": digest,
        "snapshot_bytes": output.stat().st_size,
        "works": len(works),
        "editions": len(eligible),
        "passages": len(passages),
        "passage_types": dict(sorted(counts.items())),
        "quran_passage_metadata": len(quran_metadata),
        "quran_surahs": len(surahs),
        "hadith_metadata": len(hadith_metadata),
        "hadith_assessments": sum(map(len, assessments.values())),
        "read_only": True,
        "host": EXPECTED_HOST,
        "captured_at_utc": datetime.now(timezone.utc).isoformat(),
    }


def main() -> int:
    load_dotenv(BACKEND_ROOT / ".env")
    url = os.getenv("SUPABASE_URL", "")
    secret_key = os.getenv("SUPABASE_SECRET_KEY", "")
    if not url or not secret_key or urlparse(url).hostname != EXPECTED_HOST:
        print("Missing new Supabase credentials or project host mismatch; no request sent.", file=sys.stderr)
        return 2
    output = Path(os.getenv("MUJAHID_RETRIEVAL_SNAPSHOT", str(DEFAULT_OUTPUT)))
    if not output.is_absolute():
        output = PROJECT_ROOT / output
    repo = SupabaseKnowledgeRepository(supabase_url=url, secret_key=secret_key, timeout_seconds=90)
    try:
        manifest = write_snapshot(repo, output)
    except Exception as exc:
        print(f"Read-only snapshot failed ({type(exc).__name__}); no Cloud writes were issued.", file=sys.stderr)
        return 3
    finally:
        repo.close()
    print(json.dumps(manifest, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
