from __future__ import annotations

from datetime import datetime, timezone
import json
from pathlib import Path
from typing import Any
from urllib.parse import urlparse

from app.knowledge.ingestion.ashqar_series import ParsedBook, SourcePage
from app.knowledge.ingestion.supabase_rest import SupabaseImportError, SupabaseKnowledgeRepository


BATCH_SIZE = 100
WORK_TYPE = "aqida"
PASSAGE_TYPE = "aqida_source_page_html"
SCHEMA_VERIFICATION_CHECKS = (
    "knowledge_schema_and_postgrest_exposure",
    "required_source_columns_and_types",
    "source_foreign_keys_and_edition_unique",
    "source_passage_unique",
    "ingestion_run_columns_and_constraints",
    "service_role_required_privileges",
)


def validate_schema_verification_data(data: dict[str, Any], supabase_url: str) -> dict[str, Any]:
    if not isinstance(data, dict):
        raise SupabaseImportError("Cloud schema verification receipt must be a JSON object.")
    host = urlparse(supabase_url).hostname
    checks = data.get("checks")
    if (
        data.get("schema") != "knowledge"
        or data.get("verification_status") != "compatible"
        or not host
        or data.get("supabase_url_host") != host
        or not isinstance(checks, dict)
        or any(checks.get(name) is not True for name in SCHEMA_VERIFICATION_CHECKS)
    ):
        raise SupabaseImportError(
            "Cloud schema receipt is missing, incompatible, incomplete, or for a different Supabase host; "
            "no database connection was opened."
        )
    return data


def load_schema_verification(path: Path, supabase_url: str) -> dict[str, Any]:
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, UnicodeDecodeError, json.JSONDecodeError) as exc:
        raise SupabaseImportError(
            f"Cannot read Cloud schema verification receipt ({type(exc).__name__}); no database connection was opened."
        ) from None
    return validate_schema_verification_data(data, supabase_url)


def validate_rights_basis_data(data: dict[str, Any]) -> dict[str, Any]:
    if not isinstance(data, dict):
        raise SupabaseImportError("Permission basis must be a JSON object.")
    required_conditions = {
        "Attribute each book to its source and edition in the application documentation.",
        "Preserve the source texts without alteration or distortion.",
        "Notify the permission contacts when the application is complete.",
        "Obtain renewed permission before any future commercial use.",
    }
    conditions = data.get("conditions")
    if (
        data.get("record_type") != "project-owner-reported-permission"
        or data.get("rights_status_for_project_scope") != "approved"
        or data.get("rag_release_status") != "pending"
        or not isinstance(conditions, list)
        or not required_conditions.issubset(set(conditions))
    ):
        raise SupabaseImportError("Permission scope or conditions are incomplete; no database connection was opened.")
    return data


def load_rights_basis(path: Path) -> dict[str, Any]:
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, UnicodeDecodeError, json.JSONDecodeError) as exc:
        raise SupabaseImportError(f"Cannot read the documented project permission basis ({type(exc).__name__}).") from None
    return validate_rights_basis_data(data)


class AshqarSeriesRepository(SupabaseKnowledgeRepository):
    """Persist verbatim page HTML to existing source tables; never writes RAG chunks."""

    def __init__(self, *, supabase_url: str, secret_key: str, rights_basis: dict[str, Any],
                 client: Any | None = None):
        self._rights_basis = validate_rights_basis_data(rights_basis)
        super().__init__(supabase_url=supabase_url, secret_key=secret_key, client=client)

    def preflight(self) -> None:
        required = {
            "source_works": "id,title,original_title,author_display,language_code,work_type",
            "source_editions": "id,source_work_id,edition_key,edition_title,publisher,publication_year,source_uri,content_checksum,license_name,license_uri,rights_holder,rights_status,review_status,publication_status,review_notes",
            "source_passages": "id,source_edition_id,passage_key,passage_type,language_code,original_text,locator,content_sha256",
            "ingestion_runs": "id,source_edition_id,status,records_seen,records_inserted,records_updated,records_skipped,error_summary",
        }
        for table, columns in required.items():
            try:
                self._request("GET", table, params={"select": columns, "limit": "0"})
            except SupabaseImportError as exc:
                raise SupabaseImportError(f"Read-only preflight failed for knowledge.{table}; no import rows were written.") from exc

    @staticmethod
    def _work_payload(book: ParsedBook) -> dict[str, Any]:
        return {
            "title": book.definition.title,
            "original_title": book.definition.title,
            "author_display": "عمر سليمان الأشقر",
            "language_code": "ar",
            "work_type": WORK_TYPE,
        }

    def _ensure_work(self, book: ParsedBook) -> str:
        expected = self._work_payload(book)
        rows = self._request("GET", "source_works", params={
            "select": ",".join(expected.keys()) + ",id",
            "title": f"eq.{book.definition.title}", "work_type": f"eq.{WORK_TYPE}",
        })
        if len(rows) > 1:
            raise SupabaseImportError(f"Multiple work rows match {book.definition.key}; resolve them manually.")
        if rows:
            if any(rows[0].get(key) != value for key, value in expected.items()):
                raise SupabaseImportError(f"Existing work metadata differs for {book.definition.key}; no rows changed.")
            return str(rows[0]["id"])
        created = self._request("POST", "source_works", json_body=expected, prefer="return=representation")
        if len(created) == 1 and created[0].get("id"):
            return str(created[0]["id"])
        rows = self._request("GET", "source_works", params={
            "select": ",".join(expected.keys()) + ",id",
            "title": f"eq.{book.definition.title}", "work_type": f"eq.{WORK_TYPE}",
        })
        if len(rows) == 1 and all(rows[0].get(k) == v for k, v in expected.items()):
            return str(rows[0]["id"])
        raise SupabaseImportError(f"Could not safely identify work {book.definition.key}.")

    @staticmethod
    def _edition_payload(book: ParsedBook, work_id: str, rights: dict[str, Any]) -> dict[str, Any]:
        return {
            "source_work_id": work_id,
            "edition_key": book.definition.edition_key,
            "edition_title": f"{book.definition.edition_label}; Ketabonline ID {book.definition.book_id}",
            "publisher": book.definition.publisher,
            "editor_or_verifier": None,
            "publication_year": book.definition.publication_year,
            "source_uri": book.source_uri,
            "content_checksum": book.source_sha256,
            "license_name": None,
            "license_uri": None,
            "rights_holder": None,
            "rights_status": "approved",
            "review_status": "pending",
            "publication_status": "draft",
            "review_notes": (
                f"Permission basis: {rights['permission_summary']} Conditions: {'; '.join(rights['conditions'])} "
                "Permission contact name, date, documentary URI, and a public license were not supplied; no such "
                "details are inferred. Original source HTML is stored verbatim per page. Scientific/text review "
                "remains pending; publication remains draft; future RAG release remains pending. "
                f"Source JSON: {book.definition.filename}; SHA-256: {book.source_sha256}; "
                f"external Ketabonline book ID: {book.definition.book_id}; recorded retrieval time UTC: "
                f"{book.retrieved_utc}."
            ),
        }

    def _ensure_edition(self, book: ParsedBook, work_id: str, rights: dict[str, Any]) -> str:
        expected = self._edition_payload(book, work_id, rights)
        selected = ",".join(expected.keys()) + ",id"
        filters = {"source_work_id": f"eq.{work_id}", "edition_key": f"eq.{book.definition.edition_key}"}
        rows = self._request("GET", "source_editions", params={"select": selected, **filters})
        if len(rows) > 1:
            raise SupabaseImportError(f"Duplicate edition rows match {book.definition.key}.")
        if rows:
            existing = rows[0]
            for key, value in expected.items():
                if existing.get(key) != value:
                    raise SupabaseImportError(f"Existing edition metadata differs for {book.definition.key}; no rows changed.")
            if existing.get("publication_status") != "draft" or existing.get("review_status") != "pending":
                raise SupabaseImportError(f"Edition {book.definition.key} is no longer pending/draft; refusing to modify it.")
            return str(existing["id"])
        created = self._request(
            "POST", "source_editions?on_conflict=source_work_id,edition_key", json_body=expected,
            prefer="resolution=ignore-duplicates,return=representation",
        )
        if len(created) == 1 and created[0].get("id"):
            return str(created[0]["id"])
        rows = self._request("GET", "source_editions", params={"select": selected, **filters})
        if len(rows) == 1 and all(rows[0].get(k) == v for k, v in expected.items()):
            return str(rows[0]["id"])
        raise SupabaseImportError(f"Could not safely identify edition {book.definition.key}.")

    def _existing_passages(self, edition_id: str) -> dict[str, dict[str, Any]]:
        result: dict[str, dict[str, Any]] = {}
        offset = 0
        while True:
            rows = self._request("GET", "source_passages", params={
                "select": "id,passage_key,passage_type,language_code,original_text,locator,content_sha256",
                "source_edition_id": f"eq.{edition_id}", "order": "passage_key.asc",
                "limit": str(BATCH_SIZE), "offset": str(offset),
            })
            for row in rows:
                key = row.get("passage_key")
                if not isinstance(key, str) or key in result:
                    raise SupabaseImportError("Existing passage keys are missing or duplicated; no rows changed.")
                result[key] = row
            if len(rows) < BATCH_SIZE:
                return result
            offset += BATCH_SIZE

    @staticmethod
    def _passage_matches(row: dict[str, Any], page: SourcePage) -> bool:
        return (
            row.get("passage_type") == PASSAGE_TYPE
            and row.get("language_code") == "ar"
            and row.get("original_text") == page.original_html
            and row.get("locator") == page.locator
            and row.get("content_sha256") == page.content_sha256
        )

    def _start_run(self, edition_id: str, count: int) -> str:
        runs = self._request("POST", "ingestion_runs", json_body={
            "source_edition_id": edition_id, "status": "running",
            "started_at": datetime.now(timezone.utc).isoformat(), "records_seen": count,
        }, prefer="return=representation")
        if len(runs) != 1 or not runs[0].get("id"):
            raise SupabaseImportError("Could not create ingestion run record.")
        return str(runs[0]["id"])

    def import_book(self, book: ParsedBook, rights: dict[str, Any]) -> dict[str, Any]:
        if validate_rights_basis_data(rights) != self._rights_basis:
            raise SupabaseImportError("Permission basis changed after repository setup; refusing import.")
        self.preflight()
        work_id = self._ensure_work(book)
        edition_id = self._ensure_edition(book, work_id, rights)
        run_id = self._start_run(edition_id, len(book.pages))
        inserted = skipped = 0
        try:
            expected = {page.passage_key: page for page in book.pages}
            existing = self._existing_passages(edition_id)
            if set(existing) - set(expected):
                raise SupabaseImportError("Edition contains passage keys absent from pinned source; refusing updates/deletes.")
            for key, row in existing.items():
                if not self._passage_matches(row, expected[key]):
                    raise SupabaseImportError(f"Existing passage {key} differs from pinned source; no overwrite attempted.")
            missing = [page for page in book.pages if page.passage_key not in existing]
            skipped = len(existing)
            for start in range(0, len(missing), BATCH_SIZE):
                batch = missing[start:start + BATCH_SIZE]
                body = [{
                    "source_edition_id": edition_id, "passage_key": p.passage_key,
                    "passage_type": PASSAGE_TYPE, "language_code": "ar",
                    "original_text": p.original_html, "locator": p.locator,
                    "content_sha256": p.content_sha256,
                } for p in batch]
                saved = self._request(
                    "POST", "source_passages?on_conflict=source_edition_id,passage_key",
                    json_body=body, prefer="resolution=ignore-duplicates,return=representation",
                )
                returned = {r.get("passage_key"): r for r in saved}
                # An empty/partial response can occur if a concurrent retry wins the unique-key race.
                if set(returned) != {p.passage_key for p in batch}:
                    refreshed = self._existing_passages(edition_id)
                    returned = {key: refreshed[key] for key in (p.passage_key for p in batch) if key in refreshed}
                if set(returned) != {p.passage_key for p in batch}:
                    raise SupabaseImportError("A page batch is incomplete; rerun after inspecting the partial ingestion run.")
                for page in batch:
                    if not self._passage_matches(returned[page.passage_key], page):
                        raise SupabaseImportError(f"Persisted page {page.passage_key} differs from source; refusing overwrite.")
                inserted += len(saved)
                skipped += len(batch) - len(saved)
                self._request("PATCH", "ingestion_runs", params={"id": f"eq.{run_id}"}, json_body={
                    "records_inserted": inserted, "records_skipped": skipped,
                }, prefer="return=minimal")
        except Exception as exc:
            self._request("PATCH", "ingestion_runs", params={"id": f"eq.{run_id}"}, json_body={
                "status": "partial" if inserted or skipped else "failed",
                "completed_at": datetime.now(timezone.utc).isoformat(),
                "records_inserted": inserted, "records_skipped": skipped,
                "error_summary": [{"stage": "source_pages", "type": type(exc).__name__}],
            }, prefer="return=minimal")
            if isinstance(exc, SupabaseImportError):
                raise
            raise SupabaseImportError(f"Page import failed ({type(exc).__name__}); run recorded for safe resume.") from None
        self._request("PATCH", "ingestion_runs", params={"id": f"eq.{run_id}"}, json_body={
            "status": "succeeded", "completed_at": datetime.now(timezone.utc).isoformat(),
            "records_inserted": inserted, "records_skipped": skipped,
        }, prefer="return=minimal")
        return {
            "work_id": work_id, "edition_id": edition_id, "ingestion_run_id": run_id,
            "pages_seen": len(book.pages), "pages_inserted": inserted, "pages_skipped": skipped,
            "rights_status": "approved", "review_status": "pending", "publication_status": "draft",
            "rag_release_status": "pending",
        }
