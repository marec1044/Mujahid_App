from __future__ import annotations

from datetime import datetime, timezone
import threading
from typing import Any

from app.knowledge.ingestion.open_hadith_muslim import (
    REPOSITORY_URL,
    RELEASE_URL,
    RIGHTS_NOTE,
    MuslimRecord,
    ParsedMuslim,
)
from app.knowledge.ingestion.supabase_rest import SupabaseImportError, SupabaseKnowledgeRepository


WORK_TITLE = "صحيح مسلم"
WORK_AUTHOR = "مسلم بن الحجاج القشيري النيسابوري"
EDITION_KEY = "open-hadith-data-muslim-v0-1-0-shamela-711"
PASSAGE_TYPE = "hadith"
_BATCH_SIZE = 200
_IMPORT_LOCK = threading.Lock()

_PREFLIGHT_COLUMNS = {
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


class OpenHadithMuslimRepository(SupabaseKnowledgeRepository):
    """Write pinned Muslim rows to the existing knowledge schema."""

    def preflight(self) -> None:
        for table, columns in _PREFLIGHT_COLUMNS.items():
            try:
                self._request("GET", table, params={"select": columns, "limit": "0"})
            except SupabaseImportError as exc:
                raise SupabaseImportError(
                    f"Read-only preflight failed for knowledge.{table}; no Muslim passages were written. "
                    "Check schema exposure, required columns, and backend SELECT access. "
                    "Write access cannot be proven without performing writes."
                ) from exc

    def _ensure_work(self) -> str:
        rows = self._request("GET", "source_works", params={
            "select": "id,title,original_title,author_display,language_code,work_type",
            "title": f"eq.{WORK_TITLE}", "work_type": "eq.hadith",
        })
        if len(rows) > 1:
            raise SupabaseImportError("Multiple matching Muslim source works exist; resolve them before importing.")
        if rows:
            row = rows[0]
            if (row.get("original_title") != WORK_TITLE or row.get("author_display") != WORK_AUTHOR
                    or row.get("language_code") != "ar"):
                raise SupabaseImportError("Matching Muslim work metadata differs; resolve it before importing.")
            return str(row["id"])
        created = self._request("POST", "source_works", json_body={
            "title": WORK_TITLE,
            "original_title": WORK_TITLE,
            "author_display": WORK_AUTHOR,
            "language_code": "ar",
            "work_type": "hadith",
        }, prefer="return=representation")
        if len(created) != 1 or not created[0].get("id"):
            raise SupabaseImportError("Could not create the Muslim source work.")
        return str(created[0]["id"])

    def _edition_payload(self, source: ParsedMuslim, work_id: str) -> dict[str, Any]:
        notes = (
            RIGHTS_NOTE + " Attribution: samt-qa / open-hadith-data. Repository: "
            f"{REPOSITORY_URL}. "
            f"Release: v{source.release_version}; release page: {RELEASE_URL}. "
            "Base text: Shamela ID 711, Sahih Muslim - Turkish edition. Shamela ID 1727 is recorded "
            "only as the second collation witness, not as the base text. Source path: "
            "jsonl/muslim.jsonl.gz. SHA-256 values: archive=" + source.archive_sha256
            + ", data=" + source.data_sha256 + ", manifest=" + source.manifest_sha256 + "."
        )
        return {
            "source_work_id": work_id,
            "edition_key": EDITION_KEY,
            "edition_title": (
                "Open Hadith Data v0.1.0 - Sahih Muslim (Shamela 711 Turkish base; "
                "Shamela 1727 second witness)"
            ),
            "publisher": None,
            "source_uri": RELEASE_URL,
            "content_checksum": source.data_sha256,
            "license_name": (
                "Oral reuse permission reported by Mujahid team lead, conditional on attribution; "
                "no written license supplied. CC BY 4.0 is not asserted for the underlying Shamela 711 text."
            ),
            "license_uri": "https://github.com/samt-qa/open-hadith-data/blob/v0.1.0/LICENSE-DATA.md",
            "rights_holder": (
                "Mujahid team lead reported oral reuse permission from samt-qa / open-hadith-data repository "
                "owners; the rights holder for the digitized Shamela 711 text is not identified by the source."
            ),
            "rights_status": "approved",
            "review_status": "pending",
            "publication_status": "draft",
            "review_notes": notes,
        }

    def _ensure_edition(self, source: ParsedMuslim, work_id: str) -> str:
        rows = self._request("GET", "source_editions", params={
            "select": (
                "id,content_checksum,rights_status,review_status,publication_status,edition_title,publisher,"
                "source_uri,license_name,license_uri,rights_holder,review_notes"
            ),
            "source_work_id": f"eq.{work_id}", "edition_key": f"eq.{EDITION_KEY}",
        })
        if len(rows) > 1:
            raise SupabaseImportError("Multiple matching Open Hadith Muslim editions exist.")
        expected = self._edition_payload(source, work_id)
        if rows:
            existing = rows[0]
            if existing.get("content_checksum") != source.data_sha256:
                raise SupabaseImportError("The existing Muslim edition checksum differs from pinned v0.1.0.")
            metadata_fields = (
                "edition_title", "publisher", "source_uri", "license_name", "license_uri",
                "rights_holder", "review_notes",
            )
            if any(existing.get(field) != expected[field] for field in metadata_fields):
                raise SupabaseImportError(
                    "The existing Muslim edition metadata differs from the pinned source record; "
                    "resolve it manually before importing."
                )
            if (existing.get("rights_status") != "approved"
                    or existing.get("review_status") != "pending"
                    or existing.get("publication_status") != "draft"):
                raise SupabaseImportError(
                    "The existing Muslim edition statuses differ from the approved import defaults; "
                    "review it manually before continuing."
                )
            return str(existing["id"])
        created = self._request(
            "POST",
            "source_editions?on_conflict=source_work_id,edition_key",
            json_body=expected,
            prefer="resolution=ignore-duplicates,return=representation",
        )
        if len(created) != 1 or not created[0].get("id"):
            raise SupabaseImportError("Could not create or identify the Open Hadith Muslim edition.")
        return str(created[0]["id"])

    def _load_existing_passages(self, edition_id: str) -> dict[str, dict[str, Any]]:
        existing: dict[str, dict[str, Any]] = {}
        offset = 0
        while True:
            page = self._request("GET", "source_passages", params={
                "select": "passage_key,passage_type,language_code,content_sha256,original_text,locator",
                "source_edition_id": f"eq.{edition_id}",
                "order": "passage_key.asc", "limit": "1000", "offset": str(offset),
            })
            for row in page:
                key = row.get("passage_key")
                if not isinstance(key, str) or key in existing:
                    raise SupabaseImportError("Database returned a missing or duplicate stable passage key.")
                existing[key] = row
            if len(page) < 1000:
                break
            offset += len(page)
        return existing

    @staticmethod
    def _record_matches(row: dict[str, Any], record: MuslimRecord) -> bool:
        return (
            row.get("passage_type") == PASSAGE_TYPE
            and row.get("language_code") == "ar"
            and row.get("content_sha256") == record.content_sha256
            and row.get("original_text") == record.text
            and row.get("locator") == record.locator
        )

    def _validate_existing_passages(self, source: ParsedMuslim, existing: dict[str, dict[str, Any]]) -> None:
        expected = {record.passage_key: record for record in source.records}
        stale = set(existing) - set(expected)
        if stale:
            raise SupabaseImportError(
                f"The Muslim edition contains {len(stale)} passage key(s) absent from pinned v0.1.0."
            )
        conflicts = [key for key, row in existing.items() if not self._record_matches(row, expected[key])]
        if conflicts:
            raise SupabaseImportError(
                f"{len(conflicts)} existing Muslim passage(s) differ from pinned v0.1.0; none will be overwritten."
            )

    def _assert_no_unresolved_runs(self, edition_id: str) -> None:
        runs = self._request("GET", "ingestion_runs", params={
            "select": "id,status,started_at,records_seen,records_inserted,records_updated,records_skipped",
            "source_edition_id": f"eq.{edition_id}",
            "status": "in.(queued,running)", "order": "created_at.asc", "limit": "20",
        })
        if runs:
            raise SupabaseImportError(
                f"The Muslim edition has {len(runs)} unresolved ingestion run(s); inspect them before retrying."
            )

    def _start_run(self, edition_id: str, records_seen: int) -> str:
        runs = self._request("POST", "ingestion_runs", json_body={
            "source_edition_id": edition_id,
            "status": "running",
            "started_at": datetime.now(timezone.utc).isoformat(),
            "records_seen": records_seen,
        }, prefer="return=representation")
        if len(runs) != 1 or not runs[0].get("id"):
            raise SupabaseImportError("Could not create the Muslim ingestion run.")
        return str(runs[0]["id"])

    def _finish_run(
        self,
        run_id: str,
        *,
        status: str,
        inserted: int,
        skipped: int,
        error_summary: list[dict[str, str]] | None = None,
    ) -> None:
        self._request("PATCH", "ingestion_runs", params={"id": f"eq.{run_id}"}, json_body={
            "status": status,
            "completed_at": datetime.now(timezone.utc).isoformat(),
            "records_inserted": inserted,
            "records_updated": 0,
            "records_skipped": skipped,
            "error_summary": error_summary or [],
        }, prefer="return=minimal")

    def import_muslim(self, source: ParsedMuslim) -> dict[str, int]:
        if not _IMPORT_LOCK.acquire(blocking=False):
            raise SupabaseImportError("Another Muslim import is running in this process.")
        try:
            return self._import_muslim_locked(source)
        finally:
            _IMPORT_LOCK.release()

    def _import_muslim_locked(self, source: ParsedMuslim) -> dict[str, int]:
        if len({record.passage_key for record in source.records}) != len(source.records):
            raise SupabaseImportError("Parsed Muslim source contains duplicate passage keys.")
        self.preflight()
        work_id = self._ensure_work()
        edition_id = self._ensure_edition(source, work_id)
        self._assert_no_unresolved_runs(edition_id)
        run_id = self._start_run(edition_id, len(source.records))
        inserted = skipped = 0
        writes_attempted = False
        try:
            existing = self._load_existing_passages(edition_id)
            self._validate_existing_passages(source, existing)
            for batch in self._chunks(list(source.records), _BATCH_SIZE):
                prior = {key: existing[key] for key in (
                    record.passage_key for record in batch if record.passage_key in existing
                )}
                changed = [record for record in batch if record.passage_key not in prior]
                skipped += len(batch) - len(changed)
                if changed:
                    writes_attempted = True
                    saved = self._request(
                        "POST",
                        "source_passages?on_conflict=source_edition_id,passage_key",
                        json_body=[{
                            "source_edition_id": edition_id,
                            "passage_key": record.passage_key,
                            "passage_type": PASSAGE_TYPE,
                            "language_code": "ar",
                            "original_text": record.text,
                            "locator": record.locator,
                            "content_sha256": record.content_sha256,
                        } for record in changed],
                        prefer="resolution=ignore-duplicates,return=representation",
                    )
                    expected = {record.passage_key: record for record in changed}
                    returned = {row.get("passage_key"): row for row in saved}
                    if set(returned) != set(expected):
                        raise SupabaseImportError(
                            "Database did not confirm every expected Muslim passage; retry after checking stored keys."
                        )
                    if any(not self._record_matches(returned[key], record)
                           for key, record in expected.items()):
                        raise SupabaseImportError("Database response differs from expected Muslim source data.")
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
                    f"Muslim import failed ({type(exc).__name__}) and run status update failed "
                    f"({type(finish_exc).__name__}); inspect stable passage keys before retrying."
                ) from None
            if isinstance(exc, SupabaseImportError):
                raise
            raise SupabaseImportError(
                f"Muslim import failed ({type(exc).__name__}); run {run_id} was marked for review."
            ) from None
        if inserted + skipped != len(source.records):
            raise SupabaseImportError("Muslim run counters do not account for every source record.")
        try:
            self._finish_run(
                run_id, status="succeeded", inserted=inserted, skipped=skipped,
            )
        except SupabaseImportError as exc:
            raise SupabaseImportError(
                f"All Muslim passage batches were verified, but run {run_id} could not be marked succeeded. "
                "Inspect the run and stable passage keys before retrying."
            ) from exc
        return {"seen": len(source.records), "inserted": inserted, "updated": 0, "skipped": skipped}
