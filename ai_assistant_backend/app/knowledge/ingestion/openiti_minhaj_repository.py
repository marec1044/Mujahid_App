from __future__ import annotations

from typing import Any

from app.knowledge.ingestion.openiti_fiqh_repository import OpenITIFiqhRepository
from app.knowledge.ingestion.openiti_minhaj import (
    BLOB_URL,
    LICENSE_NAME,
    LICENSE_URL,
    ParsedMinhajSource,
    RIGHTS_NOTE,
)
from app.knowledge.ingestion.supabase_rest import SupabaseImportError


_PAGE_SIZE = 100


class OpenITIMinhajRepository(OpenITIFiqhRepository):
    """Persist al-Minhaj with its own edition and a separately flagged editorial passage."""

    def _edition_payload(self, source: ParsedMinhajSource, work_id: str) -> dict[str, Any]:
        span = source.suspected_editorial_preface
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
                f"{RIGHTS_NOTE} Bibliographic metadata recorded by OpenITI: publisher {source.publisher}, "
                f"place {source.place}. Editor, publication year, and edition number are unknown and are NULL. "
                "The source questionnaire is unanswered and print collation is unverified. Source attribution: "
                f"OpenITI, {source.openiti_id}; pinned commit {source.commit}. SHA-256: {source.source_sha256}; "
                f"bytes: {source.source_bytes}. A suspected editorial preface is retained in a separate passage "
                f"and not attributed to al-Nawawi; its prose span is [{span['source_byte_start']}, "
                f"{span['source_byte_end_exclusive']}) at source lines {span['source_line_start']}–"
                f"{span['source_line_end']}. Source file: {BLOB_URL}."
            ),
        }

    def _existing_passages(self, edition_id: str) -> dict[str, dict[str, Any]]:
        """Read all passage rows in pages; this edition contains 219 rows."""
        result: dict[str, dict[str, Any]] = {}
        offset = 0
        while True:
            rows = self._request("GET", "source_passages", params={
                "select": "id,passage_key,passage_type,language_code,original_text,locator,content_sha256",
                "source_edition_id": f"eq.{edition_id}",
                "order": "passage_key.asc",
                "limit": str(_PAGE_SIZE),
                "offset": str(offset),
            })
            for row in rows:
                key = row.get("passage_key")
                if not isinstance(key, str) or key in result:
                    raise SupabaseImportError("Database returned a missing or duplicate passage key.")
                result[key] = row
            if len(rows) < _PAGE_SIZE:
                return result
            offset += _PAGE_SIZE
