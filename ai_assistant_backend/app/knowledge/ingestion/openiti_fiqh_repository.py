from __future__ import annotations

from datetime import datetime, timezone
from typing import Any

from app.knowledge.ingestion.openiti_fiqh import (
    BLOB_URL,
    LICENSE_NAME,
    LICENSE_URL,
    ParsedFiqhSource,
    RIGHTS_NOTE,
)
from app.knowledge.ingestion.supabase_rest import SupabaseImportError, SupabaseKnowledgeRepository


WORK_TYPE = "fiqh"
PASSAGE_TYPE = "book"
_BATCH_SIZE = 100


class OpenITIFiqhRepository(SupabaseKnowledgeRepository):
    """Persist one pinned OpenITI fiqh work, edition, and verbatim source passage."""

    def preflight(self) -> None:
        columns = {
            "source_works": "id,title,original_title,author_display,language_code,work_type",
            "source_editions": (
                "id,source_work_id,edition_key,edition_title,publisher,editor_or_verifier,publication_year,source_uri,"
                "content_checksum,license_name,license_uri,rights_holder,rights_status,review_status,"
                "publication_status,review_notes"
            ),
            "source_passages": (
                "id,source_edition_id,passage_key,passage_type,language_code,original_text,locator,content_sha256"
            ),
            "ingestion_runs": "id,source_edition_id,status,records_seen,records_inserted,records_skipped",
        }
        for table, selected in columns.items():
            try:
                self._request("GET", table, params={"select": selected, "limit": "0"})
            except SupabaseImportError as exc:
                raise SupabaseImportError(
                    f"Read-only preflight failed for knowledge.{table}; no rows were created. "
                    "Check schema exposure and backend SELECT access."
                ) from exc

    @staticmethod
    def _edition_key(source: ParsedFiqhSource) -> str:
        return f"openiti-{source.openiti_id}-{source.commit}"

    def _ensure_work(self, source: ParsedFiqhSource) -> str:
        expected = {
            "title": source.title,
            "original_title": source.title,
            "author_display": source.author,
            "language_code": "ar",
            "work_type": WORK_TYPE,
        }
        rows = self._request("GET", "source_works", params={
            "select": ",".join(expected),
            "title": f"eq.{source.title}",
            "work_type": f"eq.{WORK_TYPE}",
        })
        if len(rows) > 1:
            raise SupabaseImportError("Multiple matching al-Risala works exist; resolve them manually.")
        if rows:
            if any(rows[0].get(key) != value for key, value in expected.items()):
                raise SupabaseImportError("The matching al-Risala work metadata differs; no rows changed.")
            return str(rows[0]["id"])
        created = self._request(
            "POST", "source_works", json_body=expected, prefer="return=representation"
        )
        if len(created) != 1 or not created[0].get("id"):
            raise SupabaseImportError("Could not create or identify the al-Risala source work.")
        return str(created[0]["id"])

    def _edition_payload(self, source: ParsedFiqhSource, work_id: str) -> dict[str, Any]:
        return {
            "source_work_id": work_id,
            "edition_key": self._edition_key(source),
            "edition_title": f"OpenITI {source.openiti_id} (pinned commit {source.commit})",
            "publisher": source.publisher,
            "editor_or_verifier": None,
            "publication_year": None,
            "source_uri": source.source_uri,
            "content_checksum": source.source_sha256,
            "license_name": LICENSE_NAME,
            "license_uri": LICENSE_URL,
            "rights_holder": "OpenITI digital corpus; third-party edition rights are not asserted as independently cleared",
            "rights_status": "pending",
            "review_status": "pending",
            "publication_status": "draft",
            "review_notes": (
                f"{RIGHTS_NOTE} Bibliographic metadata recorded by OpenITI: publisher {source.publisher}; "
                f"place {source.place}; author death {source.author_death_hijri} AH. Editor, publication year, "
                "and edition number are unknown and intentionally stored as NULL. The source questionnaire "
                "is unanswered and print collation is unverified. Source attribution: OpenITI, "
                f"{source.openiti_id}; pinned commit {source.commit}. SHA-256: {source.source_sha256}; "
                f"bytes: {source.source_bytes}. Source file: {BLOB_URL}. The complete source file, including "
                "its OpenITI header and markup, is preserved verbatim as one source passage."
            ),
        }

    def _ensure_edition(self, source: ParsedFiqhSource, work_id: str) -> str:
        expected = self._edition_payload(source, work_id)
        selected = ",".join(expected.keys()) + ",id"
        rows = self._request("GET", "source_editions", params={
            "select": selected,
            "source_work_id": f"eq.{work_id}",
            "edition_key": f"eq.{self._edition_key(source)}",
        })
        if len(rows) > 1:
            raise SupabaseImportError("Multiple matching OpenITI editions exist; resolve them manually.")
        if rows:
            existing = rows[0]
            for key, value in expected.items():
                if existing.get(key) != value:
                    raise SupabaseImportError("The matching OpenITI edition differs; no rows changed.")
            if (existing.get("review_status") != "pending"
                    or existing.get("publication_status") != "draft"):
                raise SupabaseImportError("Existing edition is no longer pending/draft; refusing to change it.")
            return str(existing["id"])
        created = self._request(
            "POST", "source_editions?on_conflict=source_work_id,edition_key", json_body=expected,
            prefer="resolution=ignore-duplicates,return=representation",
        )
        if len(created) == 1 and created[0].get("id"):
            return str(created[0]["id"])
        rows = self._request("GET", "source_editions", params={
            "select": selected,
            "source_work_id": f"eq.{work_id}",
            "edition_key": f"eq.{self._edition_key(source)}",
        })
        if len(rows) == 1 and all(rows[0].get(key) == value for key, value in expected.items()):
            return str(rows[0]["id"])
        raise SupabaseImportError("Could not create or safely identify the OpenITI edition.")

    def _existing_passages(self, edition_id: str) -> dict[str, dict[str, Any]]:
        rows = self._request("GET", "source_passages", params={
            "select": "id,passage_key,passage_type,language_code,original_text,locator,content_sha256",
            "source_edition_id": f"eq.{edition_id}",
            "order": "passage_key.asc",
            "limit": str(_BATCH_SIZE),
        })
        result: dict[str, dict[str, Any]] = {}
        for row in rows:
            key = row.get("passage_key")
            if not isinstance(key, str) or key in result:
                raise SupabaseImportError("Database returned a missing or duplicate passage key.")
            result[key] = row
        return result

    @staticmethod
    def _passage_matches(row: dict[str, Any], unit: Any) -> bool:
        return (
            row.get("passage_type") == PASSAGE_TYPE
            and row.get("language_code") == "ar"
            and row.get("original_text") == unit.text
            and row.get("locator") == unit.locator
            and row.get("content_sha256") == unit.content_sha256
        )

    def _write_passages(self, source: ParsedFiqhSource, edition_id: str) -> tuple[int, int]:
        expected = {unit.passage_key: unit for unit in source.passages}
        if len(expected) != len(source.passages):
            raise SupabaseImportError("Parsed source contains duplicate passage keys.")
        existing = self._existing_passages(edition_id)
        if set(existing) - set(expected):
            raise SupabaseImportError("Edition contains unexpected passage keys; resolve them manually.")
        for key, row in existing.items():
            if not self._passage_matches(row, expected[key]):
                raise SupabaseImportError("Existing source passage differs from pinned text; no rows changed.")
        missing = [unit for unit in source.passages if unit.passage_key not in existing]
        for start in range(0, len(missing), _BATCH_SIZE):
            batch = missing[start:start + _BATCH_SIZE]
            saved = self._request(
                "POST", "source_passages?on_conflict=source_edition_id,passage_key",
                json_body=[{
                    "source_edition_id": edition_id,
                    "passage_key": unit.passage_key,
                    "passage_type": PASSAGE_TYPE,
                    "language_code": "ar",
                    "original_text": unit.text,
                    "locator": unit.locator,
                    "content_sha256": unit.content_sha256,
                } for unit in batch],
                prefer="resolution=ignore-duplicates,return=representation",
            )
            returned = {row.get("passage_key"): row for row in saved}
            if set(returned) != {unit.passage_key for unit in batch}:
                raise SupabaseImportError("Not every inserted passage was returned; inspect stable keys before retry.")
            for unit in batch:
                if not self._passage_matches(returned[unit.passage_key], unit):
                    raise SupabaseImportError("Inserted source passage differs from pinned text.")
        return len(missing), len(existing)

    def import_source(self, source: ParsedFiqhSource) -> dict[str, Any]:
        self.preflight()
        work_id = self._ensure_work(source)
        edition_id = self._ensure_edition(source, work_id)
        runs = self._request("POST", "ingestion_runs", json_body={
            "source_edition_id": edition_id,
            "status": "running",
            "started_at": datetime.now(timezone.utc).isoformat(),
            "records_seen": len(source.passages),
        }, prefer="return=representation")
        if len(runs) != 1 or not runs[0].get("id"):
            raise SupabaseImportError("Could not create an ingestion run record.")
        run_id = str(runs[0]["id"])
        inserted = skipped = 0
        try:
            inserted, skipped = self._write_passages(source, edition_id)
        except Exception as exc:
            self._request("PATCH", "ingestion_runs", params={"id": f"eq.{run_id}"}, json_body={
                "status": "partial" if inserted else "failed",
                "completed_at": datetime.now(timezone.utc).isoformat(),
                "records_inserted": inserted,
                "records_skipped": skipped,
                "error_summary": [{"stage": "import", "type": type(exc).__name__}],
            }, prefer="return=minimal")
            if isinstance(exc, SupabaseImportError):
                raise
            raise SupabaseImportError(f"Fiqh source import failed ({type(exc).__name__}).") from None
        self._request("PATCH", "ingestion_runs", params={"id": f"eq.{run_id}"}, json_body={
            "status": "succeeded",
            "completed_at": datetime.now(timezone.utc).isoformat(),
            "records_inserted": inserted,
            "records_skipped": skipped,
        }, prefer="return=minimal")
        return {
            "work_id": work_id,
            "edition_id": edition_id,
            "source_sha256": source.source_sha256,
            "passages_seen": len(source.passages),
            "passages_inserted": inserted,
            "passages_skipped": skipped,
            "review_status": "pending",
            "publication_status": "draft",
            "fiqh_records_created": 0,
        }
