from __future__ import annotations

from datetime import datetime, timezone
from typing import Any

from app.knowledge.ingestion.fiqh_muyassar import ParsedSource, Passage, validate_rights_decision_data
from app.knowledge.ingestion.supabase_rest import SupabaseImportError, SupabaseKnowledgeRepository


_BATCH_SIZE = 100


class FiqhMuyassarRepository(SupabaseKnowledgeRepository):
    """Idempotent repository adapter using only existing knowledge tables."""

    def __init__(self, *, supabase_url: str, secret_key: str, rights_decision: dict[str, Any]):
        super().__init__(supabase_url=supabase_url, secret_key=secret_key)
        self._rights_decision = rights_decision

    @staticmethod
    def _edition_key(source: ParsedSource) -> str:
        return f"shamela-{source.book_id}-{source.source_sha256}"

    def _preflight(self) -> None:
        columns = {
            "source_works": "id,title,original_title,author_display,language_code,work_type",
            "source_editions": (
                "id,source_work_id,edition_key,edition_title,publisher,editor_or_verifier,publication_year,source_uri,"
                "content_checksum,license_name,license_uri,rights_holder,rights_status,review_status,publication_status,"
                "review_notes"
            ),
            "source_passages": (
                "id,source_edition_id,passage_key,passage_type,language_code,original_text,locator,content_sha256"
            ),
            "ingestion_runs": "id,source_edition_id,status,records_seen,records_inserted,records_skipped",
        }
        for table, selected in columns.items():
            self._request("GET", table, params={"select": selected, "limit": "0"})

    def _ensure_work(self, source: ParsedSource) -> str:
        expected = {
            "title": source.title,
            "original_title": source.title,
            "author_display": source.author,
            "language_code": "ar",
            "work_type": "fiqh",
        }
        rows = self._request("GET", "source_works", params={
            "select": ",".join(expected), "title": f"eq.{source.title}", "work_type": "eq.fiqh",
        })
        if len(rows) > 1:
            raise SupabaseImportError("Multiple matching al-Fiqh al-Muyassar works exist.")
        if rows:
            if any(rows[0].get(key) != value for key, value in expected.items()):
                raise SupabaseImportError("Existing work metadata differs; no rows changed.")
            return str(rows[0]["id"])
        created = self._request("POST", "source_works", json_body=expected, prefer="return=representation")
        if len(created) != 1 or not created[0].get("id"):
            raise SupabaseImportError("Could not create or identify the source work.")
        return str(created[0]["id"])

    def _edition_payload(self, source: ParsedSource, work_id: str) -> dict[str, Any]:
        decision = self._rights_decision
        return {
            "source_work_id": work_id,
            "edition_key": self._edition_key(source),
            "edition_title": "الفقه الميسر في ضوء الكتاب والسنة، الطبعة الأولى (1424هـ)، نص Shamela 22726",
            "publisher": source.publisher,
            "editor_or_verifier": None,
            "publication_year": None,
            "source_uri": source.source_uri,
            "content_checksum": source.source_sha256,
            "license_name": decision.get("license_name"),
            "license_uri": decision.get("license_uri"),
            "rights_holder": decision["rights_holder"],
            "rights_status": "approved",
            "review_status": "pending",
            "publication_status": "draft",
            "review_notes": (
                "Source text: QuranGallery / al-Maktaba al-Shamela book ID 22726; print source: King Fahd Complex, "
                "first edition, 1424 AH. Permission basis and attribution must be preserved from the separately "
                "reviewed rights decision. PDF comparison and print collation are not asserted. "
                f"Extracted text SHA-256: {source.source_sha256}; passages preserve page and heading locators. "
                f"Permission summary: {decision['permission_summary']}. Use scope: {decision['use_scope']}. "
                f"License obligations: {decision['license_obligations_summary']}. "
                f"Decision basis: {decision['decision_basis']}. Evidence URI: "
                f"{decision.get('permission_evidence_uri') or 'not separately linked'}; license: "
                f"{decision.get('license_name') or 'permission-based'}, {decision.get('license_uri') or 'no license URI recorded'}."
            ),
        }

    def _ensure_edition(self, source: ParsedSource, work_id: str) -> str:
        expected = self._edition_payload(source, work_id)
        selected = ",".join(expected) + ",id"
        rows = self._request("GET", "source_editions", params={
            "select": selected, "source_work_id": f"eq.{work_id}",
            "edition_key": f"eq.{self._edition_key(source)}",
        })
        if len(rows) > 1:
            raise SupabaseImportError("Duplicate matching editions exist; refusing to continue.")
        if rows:
            if any(rows[0].get(key) != value for key, value in expected.items()):
                raise SupabaseImportError("Existing edition differs from the approved source; no rows changed.")
            return str(rows[0]["id"])
        created = self._request(
            "POST", "source_editions?on_conflict=source_work_id,edition_key", json_body=expected,
            prefer="resolution=ignore-duplicates,return=representation",
        )
        if len(created) == 1 and created[0].get("id"):
            return str(created[0]["id"])
        rows = self._request("GET", "source_editions", params={
            "select": selected, "source_work_id": f"eq.{work_id}",
            "edition_key": f"eq.{self._edition_key(source)}",
        })
        if len(rows) == 1 and all(rows[0].get(k) == v for k, v in expected.items()):
            return str(rows[0]["id"])
        raise SupabaseImportError("Could not safely identify the edition after insert.")

    @staticmethod
    def _matches(row: dict[str, Any], passage: Passage) -> bool:
        return (row.get("passage_type") == "book" and row.get("language_code") == "ar"
                and row.get("original_text") == passage.text and row.get("locator") == passage.locator
                and row.get("content_sha256") == passage.content_sha256)

    def _write_passages(self, source: ParsedSource, edition_id: str) -> tuple[int, int]:
        expected = {p.passage_key: p for p in source.passages}
        rows = self._request("GET", "source_passages", params={
            "select": "id,passage_key,passage_type,language_code,original_text,locator,content_sha256",
            "source_edition_id": f"eq.{edition_id}", "order": "passage_key.asc", "limit": "1000",
        })
        existing: dict[str, dict[str, Any]] = {}
        for row in rows:
            key = row.get("passage_key")
            if not isinstance(key, str) or key in existing:
                raise SupabaseImportError("Database returned a missing or duplicate passage key.")
            existing[key] = row
        if set(existing) - set(expected):
            raise SupabaseImportError("Edition contains unexpected passages; refusing to alter them.")
        for key, row in existing.items():
            if not self._matches(row, expected[key]):
                raise SupabaseImportError("An existing passage differs from the pinned source.")
        missing = [p for p in source.passages if p.passage_key not in existing]
        for start in range(0, len(missing), _BATCH_SIZE):
            batch = missing[start:start + _BATCH_SIZE]
            saved = self._request(
                "POST", "source_passages?on_conflict=source_edition_id,passage_key",
                json_body=[{
                    "source_edition_id": edition_id, "passage_key": p.passage_key, "passage_type": "book",
                    "language_code": "ar", "original_text": p.text, "locator": p.locator,
                    "content_sha256": p.content_sha256,
                } for p in batch],
                prefer="resolution=ignore-duplicates,return=representation",
            )
            returned = {r.get("passage_key"): r for r in saved}
            if set(returned) != {p.passage_key for p in batch}:
                raise SupabaseImportError("Inserted passage batch was incomplete; inspect keys before retry.")
            if any(not self._matches(returned[p.passage_key], p) for p in batch):
                raise SupabaseImportError("Inserted passage differs from the pinned source.")
        return len(missing), len(existing)

    def import_source(self, source: ParsedSource) -> dict[str, Any]:
        try:
            validate_rights_decision_data(self._rights_decision, source)
        except ValueError as exc:
            raise SupabaseImportError(f"Rights approval failed ({type(exc).__name__}).") from None
        self._preflight()
        work_id = self._ensure_work(source)
        edition_id = self._ensure_edition(source, work_id)
        now = datetime.now(timezone.utc).isoformat()
        runs = self._request("POST", "ingestion_runs", json_body={
            "source_edition_id": edition_id, "status": "running", "started_at": now,
            "records_seen": len(source.passages),
        }, prefer="return=representation")
        if len(runs) != 1 or not runs[0].get("id"):
            raise SupabaseImportError("Could not create an ingestion run.")
        run_id = str(runs[0]["id"])
        inserted = skipped = 0
        try:
            inserted, skipped = self._write_passages(source, edition_id)
        except Exception as exc:
            self._request("PATCH", "ingestion_runs", params={"id": f"eq.{run_id}"}, json_body={
                "status": "partial" if inserted else "failed", "completed_at": datetime.now(timezone.utc).isoformat(),
                "records_inserted": inserted, "records_skipped": skipped,
                "error_summary": [{"stage": "import", "type": type(exc).__name__}],
            }, prefer="return=minimal")
            if isinstance(exc, SupabaseImportError):
                raise
            raise SupabaseImportError(f"Import failed ({type(exc).__name__}).") from None
        self._request("PATCH", "ingestion_runs", params={"id": f"eq.{run_id}"}, json_body={
            "status": "succeeded", "completed_at": datetime.now(timezone.utc).isoformat(),
            "records_inserted": inserted, "records_skipped": skipped,
        }, prefer="return=minimal")
        return {"work_id": work_id, "edition_id": edition_id, "source_sha256": source.source_sha256,
                "passages_seen": len(source.passages), "passages_inserted": inserted,
                "passages_skipped": skipped, "review_status": "pending", "publication_status": "draft"}
