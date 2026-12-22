from __future__ import annotations

from datetime import datetime, timezone
import threading
import uuid
from typing import Any

from app.knowledge.ingestion.openiti_nawawi_arbaeen import (
    BLOB_URL,
    LICENSE_NAME,
    LICENSE_URL,
    OPENITI_ID,
    RIGHTS_NOTE,
    ArbaeenUnit,
    ParsedArbaeen,
    SourceAssessment,
)
from app.knowledge.ingestion.supabase_rest import SupabaseImportError, SupabaseKnowledgeRepository


WORK_TITLE = "الأربعون النووية"
WORK_AUTHOR = "أبو زكريا محيي الدين يحيى بن شرف النووي"
EDITION_KEY = f"openiti-{OPENITI_ID}-6dca5e250b9e4405b93c4a5e73cfffdef5d7fef7"
PASSAGE_TYPE = "hadith"
PREFACE_TYPE = "preface"
NUMBERING_SCHEME = f"Hadith sequence in OpenITI {OPENITI_ID} at pinned commit"
ASSESSMENT_NAMESPACE = uuid.UUID("3d294a92-75c8-4e97-a52a-9c6352a2d3fe")
_BATCH_SIZE = 100
_IMPORT_LOCK = threading.Lock()

_PREFLIGHT_COLUMNS = {
    "source_works": "id,title,original_title,author_display,language_code,work_type",
    "source_editions": (
        "id,source_work_id,edition_key,edition_title,publisher,editor_or_verifier,publication_year,source_uri,"
        "content_checksum,license_name,license_uri,rights_holder,rights_status,review_status,publication_status,"
        "review_notes"
    ),
    "source_passages": (
        "id,source_edition_id,passage_key,passage_type,language_code,original_text,locator,content_sha256"
    ),
    "hadith_metadata": (
        "passage_id,source_edition_id,passage_type,numbering_scheme,hadith_number,alternate_numbers,"
        "book_reference,chapter_reference,narrator_text"
    ),
    "hadith_assessments": (
        "id,hadith_passage_id,assessor_name,grade,assessment_reference,assessment_edition_id,notes,assessed_at"
    ),
    "ingestion_runs": (
        "id,source_edition_id,status,started_at,completed_at,records_seen,records_inserted,records_updated,"
        "records_skipped,error_summary,created_at"
    ),
}


class OpenITINawawiRepository(SupabaseKnowledgeRepository):
    """Persist the pinned OpenITI preface and 42 hadiths without rewriting source text."""

    def preflight(self) -> None:
        for table, columns in _PREFLIGHT_COLUMNS.items():
            try:
                self._request("GET", table, params={"select": columns, "limit": "0"})
            except SupabaseImportError as exc:
                raise SupabaseImportError(
                    f"Read-only preflight failed for knowledge.{table}; no rows were created. "
                    "Check schema exposure and backend SELECT access. This check does not prove write grants."
                ) from exc

    def _ensure_work(self) -> str:
        rows = self._request("GET", "source_works", params={
            "select": "id,title,original_title,author_display,language_code,work_type",
            "title": f"eq.{WORK_TITLE}",
            "work_type": "eq.hadith",
        })
        if len(rows) > 1:
            raise SupabaseImportError("Multiple al-Arba'in al-Nawawiyya source works exist; resolve them manually.")
        expected = {
            "title": WORK_TITLE,
            "original_title": WORK_TITLE,
            "author_display": WORK_AUTHOR,
            "language_code": "ar",
            "work_type": "hadith",
        }
        if rows:
            if any(rows[0].get(key) != value for key, value in expected.items()):
                raise SupabaseImportError("The matching source work metadata differs; resolve it manually.")
            return str(rows[0]["id"])
        created = self._request("POST", "source_works", json_body=expected, prefer="return=representation")
        if len(created) != 1 or not created[0].get("id"):
            raise SupabaseImportError("Could not create the al-Arba'in al-Nawawiyya source work.")
        return str(created[0]["id"])

    def _edition_payload(self, source: ParsedArbaeen, work_id: str) -> dict[str, Any]:
        return {
            "source_work_id": work_id,
            "edition_key": EDITION_KEY,
            "edition_title": f"OpenITI {OPENITI_ID} (pinned commit 6dca5e250b9e4405b93c4a5e73cfffdef5d7fef7)",
            "publisher": "دار المنهاج للنشر والتوزيع، لبنان - بيروت",
            "editor_or_verifier": None,
            "publication_year": 2009,
            "source_uri": source.units[0].locator["source"]["source_uri"],
            "content_checksum": source.source_sha256,
            "license_name": LICENSE_NAME,
            "license_uri": LICENSE_URL,
            "rights_holder": "OpenITI digital corpus; third-party edition rights are not asserted as cleared",
            "rights_status": "pending",
            "review_status": "pending",
            "publication_status": "draft",
            "review_notes": (
                RIGHTS_NOTE + " Source attribution: OpenITI (Open Islamicate Texts Initiative), "
                f"{OPENITI_ID}; pinned commit 6dca5e250b9e4405b93c4a5e73cfffdef5d7fef7. "
                f"SHA-256: {source.source_sha256}; bytes: {source.source_bytes}. "
                f"Source file: {BLOB_URL}. The source has one author preface and 42 hadith units. "
                "No standalone chapter on ضبط خفي ألفاظها occurs in the pinned file. "
                "Retain the original file unchanged. Any future adaptation must be attributed, "
                "changes disclosed, non-commercial, and shared under CC BY-NC-SA 4.0. "
                "OpenITI's corpus license is not asserted to resolve every third-party right."
            ),
        }

    def _ensure_edition(self, source: ParsedArbaeen, work_id: str) -> str:
        expected = self._edition_payload(source, work_id)
        rows = self._request("GET", "source_editions", params={
            "select": ",".join(_PREFLIGHT_COLUMNS["source_editions"].split(",")),
            "source_work_id": f"eq.{work_id}",
            "edition_key": f"eq.{EDITION_KEY}",
        })
        if len(rows) > 1:
            raise SupabaseImportError("Multiple matching OpenITI editions exist; resolve them manually.")
        if rows:
            existing = rows[0]
            checked = (
                "edition_title", "publisher", "editor_or_verifier", "publication_year", "source_uri",
                "content_checksum", "license_name", "license_uri", "rights_holder", "review_notes",
            )
            if any(existing.get(key) != expected.get(key) for key in checked):
                raise SupabaseImportError("The existing OpenITI edition metadata/checksum differs; no rows changed.")
            if existing.get("rights_status") in {"restricted", "denied"}:
                raise SupabaseImportError("The matching edition has restricted or denied rights status.")
            if existing.get("review_status") == "rejected":
                raise SupabaseImportError("The matching edition is rejected.")
            if existing.get("publication_status") in {"published", "archived"}:
                raise SupabaseImportError("The matching edition is published or archived; refusing to alter it.")
            return str(existing["id"])
        created = self._request(
            "POST", "source_editions?on_conflict=source_work_id,edition_key", json_body=expected,
            prefer="resolution=ignore-duplicates,return=representation",
        )
        if len(created) == 1 and created[0].get("id"):
            return str(created[0]["id"])
        # A concurrent creator may win the unique edition key; read and validate its row.
        rows = self._request("GET", "source_editions", params={
            "select": _PREFLIGHT_COLUMNS["source_editions"],
            "source_work_id": f"eq.{work_id}",
            "edition_key": f"eq.{EDITION_KEY}",
        })
        if len(rows) == 1 and all(rows[0].get(key) == expected.get(key) for key in (
            "edition_title", "source_uri", "content_checksum", "license_name", "license_uri", "review_notes"
        )):
            return str(rows[0]["id"])
        raise SupabaseImportError("Could not create or safely identify the OpenITI edition.")

    def _assert_no_unresolved_runs(self, edition_id: str) -> None:
        rows = self._request("GET", "ingestion_runs", params={
            "select": "id,status,started_at,records_seen,records_inserted,records_updated,records_skipped",
            "source_edition_id": f"eq.{edition_id}",
            "status": "in.(queued,running)",
            "order": "created_at.asc",
            "limit": "50",
        })
        if rows:
            raise SupabaseImportError(
                f"Found {len(rows)} unresolved ingestion run(s); inspect them before starting another run."
            )

    def _start_run(self, edition_id: str, records_seen: int) -> str:
        rows = self._request("POST", "ingestion_runs", json_body={
            "source_edition_id": edition_id,
            "status": "running",
            "started_at": datetime.now(timezone.utc).isoformat(),
            "records_seen": records_seen,
        }, prefer="return=representation")
        if len(rows) != 1 or not rows[0].get("id"):
            raise SupabaseImportError("Could not create an ingestion run.")
        return str(rows[0]["id"])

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

    def _load_passages(self, edition_id: str) -> dict[str, dict[str, Any]]:
        result: dict[str, dict[str, Any]] = {}
        offset = 0
        while True:
            page = self._request("GET", "source_passages", params={
                "select": "id,passage_key,passage_type,language_code,original_text,locator,content_sha256",
                "source_edition_id": f"eq.{edition_id}",
                "order": "passage_key.asc", "limit": str(_BATCH_SIZE), "offset": str(offset),
            })
            for row in page:
                key = row.get("passage_key")
                if not isinstance(key, str) or key in result:
                    raise SupabaseImportError("Database returned a missing or duplicate passage key.")
                result[key] = row
            if len(page) < _BATCH_SIZE:
                return result
            offset += len(page)

    @staticmethod
    def _passage_matches(row: dict[str, Any], unit: ArbaeenUnit) -> bool:
        return (
            row.get("passage_type") == unit.passage_type
            and row.get("language_code") == "ar"
            and row.get("original_text") == unit.text
            and row.get("locator") == unit.locator
            and row.get("content_sha256") == unit.content_sha256
        )

    def _validate_and_write_passages(
        self, source: ParsedArbaeen, edition_id: str, write_started: list[bool]
    ) -> tuple[dict[str, str], int, int]:
        expected = {unit.passage_key: unit for unit in source.units}
        existing = self._load_passages(edition_id)
        stale = set(existing) - set(expected)
        if stale:
            raise SupabaseImportError(f"Edition contains {len(stale)} passage key(s) absent from pinned OpenITI.")
        conflicts = [key for key, row in existing.items() if not self._passage_matches(row, expected[key])]
        if conflicts:
            raise SupabaseImportError(
                f"{len(conflicts)} existing passage(s) differ from pinned source; none were overwritten."
            )
        missing = [unit for unit in source.units if unit.passage_key not in existing]
        for offset in range(0, len(missing), _BATCH_SIZE):
            batch = missing[offset:offset + _BATCH_SIZE]
            write_started[0] = True
            saved = self._request(
                "POST", "source_passages?on_conflict=source_edition_id,passage_key",
                json_body=[{
                    "source_edition_id": edition_id,
                    "passage_key": unit.passage_key,
                    "passage_type": unit.passage_type,
                    "language_code": "ar",
                    "original_text": unit.text,
                    "locator": unit.locator,
                    "content_sha256": unit.content_sha256,
                } for unit in batch],
                prefer="resolution=ignore-duplicates,return=representation",
            )
            returned = {row.get("passage_key"): row for row in saved}
            if set(returned) != {unit.passage_key for unit in batch}:
                raise SupabaseImportError("Not every inserted passage was returned; retry after inspecting stable keys.")
            for unit in batch:
                if not self._passage_matches(returned[unit.passage_key], unit):
                    raise SupabaseImportError("Inserted passage differs from pinned source; no existing row was replaced.")
                existing[unit.passage_key] = returned[unit.passage_key]
        ids = {key: str(row["id"]) for key, row in existing.items()}
        return ids, len(missing), len(source.units) - len(missing)

    @staticmethod
    def _expected_metadata(source: ParsedArbaeen, edition_id: str, passage_ids: dict[str, str]) -> list[dict[str, Any]]:
        rows = []
        for unit in source.hadith_units:
            rows.append({
                "passage_id": passage_ids[unit.passage_key],
                "source_edition_id": edition_id,
                "passage_type": PASSAGE_TYPE,
                "numbering_scheme": NUMBERING_SCHEME,
                "hadith_number": str(unit.hadith_number),
                "alternate_numbers": [],
                "book_reference": WORK_TITLE,
                "chapter_reference": unit.heading,
                "narrator_text": None,
            })
        return rows

    def _validate_and_write_metadata(
        self, source: ParsedArbaeen, edition_id: str, passage_ids: dict[str, str], write_started: list[bool]
    ) -> int:
        expected = self._expected_metadata(source, edition_id, passage_ids)
        rows = self._request("GET", "hadith_metadata", params={
            "select": _PREFLIGHT_COLUMNS["hadith_metadata"],
            "source_edition_id": f"eq.{edition_id}",
            "order": "hadith_number.asc", "limit": "1000",
        })
        expected_by_id = {row["passage_id"]: row for row in expected}
        existing_by_id = {row.get("passage_id"): row for row in rows}
        if len(existing_by_id) != len(rows):
            raise SupabaseImportError("Duplicate hadith_metadata passage identifiers were returned.")
        if set(existing_by_id) - set(expected_by_id):
            raise SupabaseImportError("Edition has unexpected hadith_metadata rows; resolve them manually.")
        for passage_id, prior in existing_by_id.items():
            if any(prior.get(key) != value for key, value in expected_by_id[passage_id].items()):
                raise SupabaseImportError("Existing hadith_metadata differs from the pinned numbering; no update made.")
        missing = [row for row in expected if row["passage_id"] not in existing_by_id]
        if missing:
            write_started[0] = True
            saved = self._request(
                "POST", "hadith_metadata?on_conflict=passage_id", json_body=missing,
                prefer="resolution=ignore-duplicates,return=representation",
            )
            saved_by_id = {row.get("passage_id"): row for row in saved}
            if set(saved_by_id) != {row["passage_id"] for row in missing}:
                raise SupabaseImportError("Not every hadith_metadata row was confirmed; inspect before retrying.")
            if any(any(saved_by_id[row["passage_id"]].get(key) != value for key, value in row.items())
                   for row in missing):
                raise SupabaseImportError("Database returned hadith_metadata different from the expected rows.")
        return len(missing)

    @staticmethod
    def _assessment_id(unit: ArbaeenUnit, item: SourceAssessment) -> str:
        stable = f"{unit.passage_key}|{item.assessor_name}|{item.reference}|{item.statement}"
        return str(uuid.uuid5(ASSESSMENT_NAMESPACE, stable))

    def _expected_assessments(
        self, source: ParsedArbaeen, edition_id: str, passage_ids: dict[str, str]
    ) -> list[dict[str, Any]]:
        result = []
        for unit, item in source.assessments:
            result.append({
                "id": self._assessment_id(unit, item),
                "hadith_passage_id": passage_ids[unit.passage_key],
                "assessor_name": item.assessor_name,
                "grade": item.statement,
                "assessment_reference": item.reference,
                "assessment_edition_id": edition_id,
                "notes": (
                    f"Source line {item.line_number} is preserved verbatim in locator. "
                    "This statement is scoped to its source context and is not generalized to the collection."
                    + (" Applies to narration 2 of hadith 27." if item.associated_narration == 2 else "")
                ),
            })
        return result

    def _validate_and_write_assessments(
        self, source: ParsedArbaeen, edition_id: str, passage_ids: dict[str, str], write_started: list[bool]
    ) -> int:
        expected = self._expected_assessments(source, edition_id, passage_ids)
        wanted_ids = {row["id"] for row in expected}
        if len(wanted_ids) != len(expected):
            raise SupabaseImportError("Assessment source identities are not unique.")
        rows = self._request("GET", "hadith_assessments", params={
            "select": _PREFLIGHT_COLUMNS["hadith_assessments"],
            "assessment_edition_id": f"eq.{edition_id}",
            "order": "id.asc", "limit": "1000",
        })
        by_id = {row.get("id"): row for row in rows}
        if len(by_id) != len(rows):
            raise SupabaseImportError("Database returned duplicate assessment identifiers.")
        expected_by_id = {row["id"]: row for row in expected}
        for assessment_id in wanted_ids & set(by_id):
            prior = by_id[assessment_id]
            if any(prior.get(key) != value for key, value in expected_by_id[assessment_id].items()):
                raise SupabaseImportError("A deterministic assessment ID exists with different content.")
        missing = [row for row in expected if row["id"] not in by_id]
        if missing:
            write_started[0] = True
            saved = self._request(
                "POST", "hadith_assessments?on_conflict=id", json_body=missing,
                prefer="resolution=ignore-duplicates,return=representation",
            )
            saved_by_id = {row.get("id"): row for row in saved}
            if set(saved_by_id) != {row["id"] for row in missing}:
                raise SupabaseImportError("Not every assessment was confirmed; retry after inspecting stored IDs.")
            if any(any(saved_by_id[row["id"]].get(key) != value for key, value in row.items())
                   for row in missing):
                raise SupabaseImportError("Database returned assessment data different from the source records.")
        return len(missing)

    def import_arbaeen(self, source: ParsedArbaeen) -> dict[str, int]:
        if not _IMPORT_LOCK.acquire(blocking=False):
            raise SupabaseImportError("Another al-Arba'in import is running in this process.")
        try:
            return self._import_locked(source)
        finally:
            _IMPORT_LOCK.release()

    def _import_locked(self, source: ParsedArbaeen) -> dict[str, int]:
        if len(source.units) != 43 or len({unit.passage_key for unit in source.units}) != 43:
            raise SupabaseImportError("Parsed OpenITI source must contain exactly 43 uniquely keyed units.")
        self.preflight()
        work_id = self._ensure_work()
        edition_id = self._ensure_edition(source, work_id)
        self._assert_no_unresolved_runs(edition_id)
        run_id = self._start_run(edition_id, len(source.units))
        write_started = [False]
        inserted = skipped = 0
        stage = "passages"
        try:
            passage_ids, inserted, skipped = self._validate_and_write_passages(source, edition_id, write_started)
            stage = "hadith_metadata"
            metadata_inserted = self._validate_and_write_metadata(
                source, edition_id, passage_ids, write_started
            )
            stage = "hadith_assessments"
            assessments_inserted = self._validate_and_write_assessments(
                source, edition_id, passage_ids, write_started
            )
            self._request("PATCH", "ingestion_runs", params={"id": f"eq.{run_id}"}, json_body={
                "records_inserted": inserted,
                "records_updated": 0,
                "records_skipped": skipped,
            }, prefer="return=minimal")
        except Exception as exc:
            try:
                self._finish_run(
                    run_id,
                    status="partial" if write_started[0] else "failed",
                    inserted=inserted,
                    skipped=skipped,
                    error_summary=[{"stage": stage, "type": type(exc).__name__}],
                )
            except Exception as finish_exc:
                raise SupabaseImportError(
                    f"Import failed ({type(exc).__name__}) and run {run_id} could not be updated "
                    f"({type(finish_exc).__name__}); inspect stable keys before retrying."
                ) from None
            if isinstance(exc, SupabaseImportError):
                raise
            raise SupabaseImportError(
                f"OpenITI import failed ({type(exc).__name__}); run {run_id} was marked for review."
            ) from None
        if inserted + skipped != len(source.units):
            raise SupabaseImportError("Run counters do not account for all 43 source passages.")
        try:
            self._finish_run(run_id, status="succeeded", inserted=inserted, skipped=skipped)
        except SupabaseImportError as exc:
            raise SupabaseImportError(
                f"Rows were verified, but run {run_id} could not be marked succeeded. Inspect before retrying."
            ) from exc
        return {
            "seen": len(source.units), "inserted": inserted, "updated": 0, "skipped": skipped,
            "hadith_metadata_inserted": metadata_inserted,
            "assessments_inserted": assessments_inserted,
        }
