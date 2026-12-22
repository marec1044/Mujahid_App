from __future__ import annotations

from app.infrastructure.secret_safety import safe_error_message

import hashlib
import json
import os
from pathlib import Path
import sys
from typing import Any

import httpx
from dotenv import load_dotenv

from app.knowledge.ingestion.fiqh_muyassar import parse_source_dir
from app.scripts.import_fiqh_muyassar import DEFAULT_RIGHTS_DECISION, DEFAULT_SOURCE_DIR


BACKEND_ROOT = Path(__file__).resolve().parents[2]


def _read(client: httpx.Client, table: str, params: dict[str, str]) -> list[dict[str, Any]]:
    try:
        response = client.get(table, params=params)
    except httpx.HTTPError as exc:
        raise RuntimeError(f"Read-only Cloud verification failed ({type(exc).__name__}).") from None
    if response.is_error:
        raise RuntimeError(f"Read-only Cloud verification returned HTTP {response.status_code} for {table}.")
    payload = response.json()
    if not isinstance(payload, list):
        raise RuntimeError(f"Cloud returned an unexpected result for {table}.")
    return payload


def verify() -> dict[str, Any]:
    load_dotenv(BACKEND_ROOT / ".env")
    url = os.getenv("SUPABASE_URL", "").rstrip("/") + "/rest/v1/"
    key = os.getenv("SUPABASE_SECRET_KEY", "")
    if not url.strip("/") or not key:
        raise RuntimeError("SUPABASE_URL or SUPABASE_SECRET_KEY is unavailable.")
    source = parse_source_dir(DEFAULT_SOURCE_DIR)
    decision = json.loads(DEFAULT_RIGHTS_DECISION.read_text(encoding="utf-8"))
    headers = {
        "apikey": key,
        "Accept-Profile": "knowledge",
        "Content-Profile": "knowledge",
    }
    # New HTTP client and direct read-only GETs, separate from the import repository instance.
    with httpx.Client(base_url=url, headers=headers, timeout=40) as client:
        works = _read(client, "source_works", {
            "select": "id,title,original_title,author_display,language_code,work_type",
            "title": f"eq.{source.title}",
            "work_type": "eq.fiqh",
        })
        if len(works) != 1:
            raise RuntimeError(f"Expected one work row; found {len(works)}.")
        work = works[0]
        if (work.get("title") != source.title or work.get("original_title") != source.title
                or work.get("author_display") != source.author or work.get("language_code") != "ar"
                or work.get("work_type") != "fiqh"):
            raise RuntimeError("Cloud work metadata does not match the pinned source.")

        editions = _read(client, "source_editions", {
            "select": "id,source_work_id,edition_key,edition_title,publisher,source_uri,content_checksum,license_name,license_uri,rights_holder,rights_status,review_status,publication_status,review_notes",
            "source_work_id": f"eq.{work['id']}",
            "edition_key": f"eq.shamela-{source.book_id}-{source.source_sha256}",
        })
        if len(editions) != 1:
            raise RuntimeError(f"Expected one linked edition row; found {len(editions)}.")
        edition = editions[0]
        if (edition.get("content_checksum") != source.source_sha256 or edition.get("source_uri") != source.source_uri
                or edition.get("publisher") != source.publisher or edition.get("rights_status") != "approved"
                or edition.get("review_status") != "pending" or edition.get("publication_status") != "draft"
                or edition.get("rights_holder") != decision.get("rights_holder")):
            raise RuntimeError("Cloud edition metadata, rights, or status differs from the approved decision.")
        for term in (decision["permission_summary"], decision["use_scope"],
                     decision["license_obligations_summary"], decision["decision_basis"]):
            if term not in (edition.get("review_notes") or ""):
                raise RuntimeError("Cloud edition review notes do not preserve all stated permission terms.")

        rows = _read(client, "source_passages", {
            "select": "id,source_edition_id,passage_key,passage_type,language_code,original_text,locator,content_sha256",
            "source_edition_id": f"eq.{edition['id']}",
            "order": "passage_key.asc",
            "limit": "1000",
        })
        expected = {p.passage_key: p for p in source.passages}
        actual = {row.get("passage_key"): row for row in rows}
        if len(actual) != len(rows) or set(actual) != set(expected):
            raise RuntimeError("Cloud passage keys are duplicated or differ from the expected source.")
        content_hashes = [row.get("content_sha256") for row in rows]
        if len(set(content_hashes)) != len(content_hashes):
            raise RuntimeError("Cloud contains duplicate passage content fingerprints.")
        if any(not row.get("original_text", "").strip() for row in rows):
            raise RuntimeError("Cloud contains an empty passage.")
        for key, passage in expected.items():
            row = actual[key]
            computed_sha = hashlib.sha256(row["original_text"].encode("utf-8")).hexdigest()
            if (row.get("source_edition_id") != edition["id"] or row.get("passage_type") != "book"
                    or row.get("language_code") != "ar" or row.get("original_text") != passage.text
                    or row.get("content_sha256") != passage.content_sha256 or computed_sha != passage.content_sha256
                    or row.get("locator") != passage.locator):
                raise RuntimeError(f"Cloud passage content, fingerprint, locator, or association differs for {key}.")

        runs = _read(client, "ingestion_runs", {
            "select": "id,source_edition_id,status,records_seen,records_inserted,records_updated,records_skipped,error_summary,started_at,completed_at",
            "source_edition_id": f"eq.{edition['id']}",
            "order": "created_at.desc",
            "limit": "20",
        })
        successful = [run for run in runs if run.get("status") == "succeeded"]
        if not successful:
            raise RuntimeError("No successful ingestion_run exists for this edition.")
        run = successful[0]
        if (run.get("records_seen") != len(source.passages)
                or run.get("records_inserted") != len(source.passages)
                or run.get("records_skipped") != 0 or run.get("completed_at") is None):
            raise RuntimeError("The successful ingestion_run counts or completion timestamp are unexpected.")

    return {
        "verification": "passed",
        "read_only": True,
        "work_id": work["id"],
        "edition_id": edition["id"],
        "ingestion_run_id": run["id"],
        "source_sha256": source.source_sha256,
        "passages": len(rows),
        "empty_passages": 0,
        "duplicate_passage_keys": 0,
        "duplicate_content_hashes": 0,
        "text_hash_and_locator_matches": len(rows),
        "ingestion_run": {key: run.get(key) for key in (
            "status", "records_seen", "records_inserted", "records_updated", "records_skipped", "completed_at"
        )},
        "rights_status": edition["rights_status"],
        "review_status": edition["review_status"],
        "publication_status": edition["publication_status"],
    }


def main() -> int:
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8")
    try:
        print(json.dumps(verify(), ensure_ascii=False, sort_keys=True))
    except Exception as exc:
        print(f"Cloud verification failed ({type(exc).__name__}): {safe_error_message(exc)}", file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
