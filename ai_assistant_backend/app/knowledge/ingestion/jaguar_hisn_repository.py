from __future__ import annotations

from datetime import datetime, timezone
import threading
from typing import Any

from app.knowledge.ingestion.jaguar_hisn_muslim import (
    DATA_PATH,
    DATA_LICENSE_URL,
    EXPECTED_ARCHIVE_SHA256,
    EXPECTED_DATA_SHA256,
    RELEASE_URL,
    RIGHTS_NOTE,
    HisnDua,
    ParsedHisn,
)
from app.knowledge.ingestion.supabase_rest import SupabaseImportError, SupabaseKnowledgeRepository


WORK_TITLE = "حصن المسلم من أذكار الكتاب والسنة"
WORK_AUTHOR = "سعيد بن علي بن وهف القحطاني"
WORK_TYPE = "dua_collection"
EDITION_KEY = "jaguar16-hisn-v1-1-0"
PASSAGE_TYPE = "dhikr"
BATCH_SIZE = 100
IMPORT_LOCK = threading.Lock()

PREFLIGHT_COLUMNS = {
    "source_works": "id,title,original_title,author_display,language_code,work_type",
    "source_editions": (
        "id,source_work_id,edition_key,edition_title,publisher,source_uri,content_checksum,license_name,"
        "license_uri,rights_holder,rights_status,review_status,publication_status,review_notes"
    ),
    "source_passages": (
        "id,source_edition_id,passage_key,passage_type,language_code,original_text,locator,content_sha256"
    ),
    "ingestion_runs": (
        "id,source_edition_id,status,started_at,completed_at,records_seen,records_inserted,records_updated,"
        "records_skipped,error_summary,created_at"
    ),
}


class JaguarHisnRepository(SupabaseKnowledgeRepository):
    """Idempotent, insert-only persistence for the pinned Hisn collection."""

    def preflight(self) -> None:
        for table, columns in PREFLIGHT_COLUMNS.items():
            try:
                self._request("GET", table, params={"select": columns, "limit": "0"})
            except SupabaseImportError as exc:
                raise SupabaseImportError(
                    f"Read-only preflight failed for knowledge.{table}; no Hisn passages were written. "
                    "Check schema exposure and backend SELECT access."
                ) from exc

    def _ensure_work(self) -> str:
        rows = self._request("GET", "source_works", params={
            "select": "id,title,original_title,author_display,language_code,work_type",
            "title": f"eq.{WORK_TITLE}",
            "work_type": f"eq.{WORK_TYPE}",
        })
        if len(rows) > 1:
            raise SupabaseImportError("Multiple matching Hisn source works exist; resolve them before importing.")
        if rows:
            row = rows[0]
            if (row.get("original_title") != WORK_TITLE or row.get("author_display") != WORK_AUTHOR
                    or row.get("language_code") != "ar"):
                raise SupabaseImportError("Matching Hisn work metadata differs; resolve it before importing.")
            return str(row["id"])
        created = self._request("POST", "source_works", json_body={
            "title": WORK_TITLE,
            "original_title": WORK_TITLE,
            "author_display": WORK_AUTHOR,
            "language_code": "ar",
            "work_type": WORK_TYPE,
        }, prefer="return=representation")
        if len(created) != 1 or not created[0].get("id"):
            raise SupabaseImportError("Could not create the Hisn source work.")
        return str(created[0]["id"])

    @staticmethod
    def _edition_payload(source: ParsedHisn, work_id: str) -> dict[str, Any]:
        return {
            "source_work_id": work_id,
            "edition_key": EDITION_KEY,
            "edition_title": "Jaguar16/open-hadith-data v1.1.0 - Hisn al-Muslim Arabic collection",
            "publisher": "Jaguar16/open-hadith-data",
            "source_uri": RELEASE_URL,
            "content_checksum": source.data_sha256,
            "license_name": (
                "Repository-owner reuse permission reported, conditional on attribution and non-commercial use; "
                "underlying digital-text rights remain pending"
            ),
            "license_uri": DATA_LICENSE_URL,
            "rights_holder": "Jaguar16/open-hadith-data repository owners (permission reported by project)"
                             "; underlying digital-text rights holder not established",
            "rights_status": "pending",
            "review_status": "pending",
            "publication_status": "draft",
            "review_notes": (
                RIGHTS_NOTE + " Attribution required: Jaguar16/open-hadith-data, release v1.1.0. "
                f"Release URL: {RELEASE_URL}. Source file: {DATA_PATH}. "
                f"SHA-256: archive={EXPECTED_ARCHIVE_SHA256}; hisn.json={source.data_sha256}. "
                "Arabic text is retained as provided; translation and transliteration fields are excluded. "
                "No hadith assessment is created from short source references."
            ),
        }

    def _ensure_edition(self, source: ParsedHisn, work_id: str) -> str:
        rows = self._request("GET", "source_editions", params={
            "select": (
                "id,content_checksum,rights_status,review_status,publication_status,edition_title,publisher,"
                "source_uri,license_name,license_uri,rights_holder,review_notes"
            ),
            "source_work_id": f"eq.{work_id}",
            "edition_key": f"eq.{EDITION_KEY}",
        })
        if len(rows) > 1:
            raise SupabaseImportError("Multiple matching Jaguar Hisn editions exist.")
        expected = self._edition_payload(source, work_id)
        if rows:
            existing = rows[0]
            if existing.get("content_checksum") != source.data_sha256:
                raise SupabaseImportError("Existing Hisn edition checksum differs from pinned v1.1.0.")
            compare_fields = tuple(key for key in expected if key != "source_work_id")
            if any(existing.get(key) != expected[key] for key in compare_fields):
                raise SupabaseImportError("Existing Hisn edition metadata differs; resolve it manually.")
            return str(existing["id"])
        created = self._request(
            "POST",
            "source_editions?on_conflict=source_work_id,edition_key",
            json_body=expected,
            prefer="resolution=ignore-duplicates,return=representation",
        )
        if len(created) != 1 or not created[0].get("id"):
            raise SupabaseImportError("Could not create or identify the Jaguar Hisn edition.")
        return str(created[0]["id"])

    def _load_existing_passages(self, edition_id: str) -> dict[str, dict[str, Any]]:
        existing: dict[str, dict[str, Any]] = {}
        offset = 0
        while True:
            page = self._request("GET", "source_passages", params={
                "select": "passage_key,passage_type,language_code,content_sha256,original_text,locator",
                "source_edition_id": f"eq.{edition_id}",
                "order": "passage_key.asc",
                "limit": "1000",
                "offset": str(offset),
            })
            for row in page:
                key = row.get("passage_key")
                if not isinstance(key, str) or key in existing:
                    raise SupabaseImportError("Database returned a missing or duplicate Hisn passage key.")
                existing[key] = row
            if len(page) < 1000:
                break
            offset += len(page)
        return existing

    @staticmethod
    def _matches(row: dict[str, Any], dua: HisnDua) -> bool:
        return (
            row.get("passage_type") == PASSAGE_TYPE
            and row.get("language_code") == "ar"
            and row.get("content_sha256") == dua.content_sha256
            and row.get("original_text") == dua.text
            and row.get("locator") == dua.locator
        )

    def _validate_existing(self, source: ParsedHisn, existing: dict[str, dict[str, Any]]) -> None:
        expected = {dua.passage_key: dua for dua in source.duas}
        stale = set(existing) - set(expected)
        if stale:
            raise SupabaseImportError(
                f"Hisn edition has {len(stale)} passage key(s) absent from pinned v1.1.0; none will be deleted."
            )
        conflicts = [key for key, row in existing.items() if not self._matches(row, expected[key])]
        if conflicts:
            raise SupabaseImportError(
                f"{len(conflicts)} existing Hisn passage(s) differ; none will be overwritten."
            )

    def _assert_no_unresolved_runs(self, edition_id: str) -> None:
        rows = self._request("GET", "ingestion_runs", params={
            "select": "id,status,started_at,records_seen,records_inserted,records_updated,records_skipped",
            "source_edition_id": f"eq.{edition_id}",
            "status": "in.(queued,running)",
            "order": "created_at.asc",
            "limit": "20",
        })
        if rows:
            raise SupabaseImportError(f"Hisn edition has {len(rows)} unresolved ingestion run(s).")

    def _start_run(self, edition_id: str, records_seen: int) -> str:
        rows = self._request("POST", "ingestion_runs", json_body={
            "source_edition_id": edition_id,
            "status": "running",
            "started_at": datetime.now(timezone.utc).isoformat(),
            "records_seen": records_seen,
        }, prefer="return=representation")
        if len(rows) != 1 or not rows[0].get("id"):
            raise SupabaseImportError("Could not create the Hisn ingestion run.")
        return str(rows[0]["id"])

    def _finish_run(self, run_id: str, *, status: str, inserted: int, skipped: int,
                    error_summary: list[dict[str, str]] | None = None) -> None:
        self._request("PATCH", "ingestion_runs", params={"id": f"eq.{run_id}"}, json_body={
            "status": status,
            "completed_at": datetime.now(timezone.utc).isoformat(),
            "records_inserted": inserted,
            "records_updated": 0,
            "records_skipped": skipped,
            "error_summary": error_summary or [],
        }, prefer="return=minimal")

    def import_hisn(self, source: ParsedHisn) -> dict[str, int]:
        if not IMPORT_LOCK.acquire(blocking=False):
            raise SupabaseImportError("Another Hisn import is running in this process.")
        try:
            return self._import_hisn_locked(source)
        finally:
            IMPORT_LOCK.release()

    def _import_hisn_locked(self, source: ParsedHisn) -> dict[str, int]:
        self.preflight()
        work_id = self._ensure_work()
        edition_id = self._ensure_edition(source, work_id)
        self._assert_no_unresolved_runs(edition_id)
        run_id = self._start_run(edition_id, len(source.duas))
        inserted = skipped = 0
        writes_attempted = False
        try:
            existing = self._load_existing_passages(edition_id)
            self._validate_existing(source, existing)
            for start in range(0, len(source.duas), BATCH_SIZE):
                batch = list(source.duas[start:start + BATCH_SIZE])
                changed = [dua for dua in batch if dua.passage_key not in existing]
                skipped += len(batch) - len(changed)
                if changed:
                    writes_attempted = True
                    saved = self._request(
                        "POST",
                        "source_passages?on_conflict=source_edition_id,passage_key",
                        json_body=[{
                            "source_edition_id": edition_id,
                            "passage_key": dua.passage_key,
                            "passage_type": PASSAGE_TYPE,
                            "language_code": "ar",
                            "original_text": dua.text,
                            "locator": dua.locator,
                            "content_sha256": dua.content_sha256,
                        } for dua in changed],
                        prefer="resolution=ignore-duplicates,return=representation",
                    )
                    expected = {dua.passage_key: dua for dua in changed}
                    returned = {row.get("passage_key"): row for row in saved}
                    if set(returned) != set(expected):
                        raise SupabaseImportError("Database did not confirm every expected Hisn passage.")
                    if any(not self._matches(returned[key], dua) for key, dua in expected.items()):
                        raise SupabaseImportError("Saved Hisn passage differs from the pinned source record.")
                    inserted += len(changed)
                    existing.update(returned)
                self._request("PATCH", "ingestion_runs", params={"id": f"eq.{run_id}"}, json_body={
                    "records_inserted": inserted,
                    "records_updated": 0,
                    "records_skipped": skipped,
                }, prefer="return=minimal")
        except Exception as exc:
            try:
                self._finish_run(
                    run_id,
                    status="partial" if inserted or writes_attempted else "failed",
                    inserted=inserted,
                    skipped=skipped,
                    error_summary=[{"stage": "import", "type": type(exc).__name__}],
                )
            except Exception as finish_exc:
                raise SupabaseImportError(
                    f"Hisn import failed ({type(exc).__name__}) and run status update failed "
                    f"({type(finish_exc).__name__}); inspect stable passage keys before retrying."
                ) from None
            if isinstance(exc, SupabaseImportError):
                raise
            raise SupabaseImportError(f"Hisn import failed ({type(exc).__name__}); run marked for review.") from None
        if inserted + skipped != len(source.duas):
            raise SupabaseImportError("Hisn run counters do not account for all source rows.")
        try:
            self._finish_run(run_id, status="succeeded", inserted=inserted, skipped=skipped)
        except SupabaseImportError as exc:
            raise SupabaseImportError(
                "All Hisn passage batches were verified, but the run could not be marked succeeded; "
                "inspect the run and stable keys before retrying."
            ) from exc
        return {"seen": len(source.duas), "inserted": inserted, "updated": 0, "skipped": skipped}
