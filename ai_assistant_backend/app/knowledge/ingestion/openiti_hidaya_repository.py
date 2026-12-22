from __future__ import annotations

from typing import Any

from app.knowledge.ingestion.openiti_fiqh_repository import OpenITIFiqhRepository
from app.knowledge.ingestion.openiti_hidaya import (
    BLOB_URL,
    LICENSE_NAME,
    LICENSE_URL,
    ParsedHidayaSource,
    RIGHTS_NOTE,
)
from app.knowledge.ingestion.supabase_rest import SupabaseImportError


_PAGE_SIZE = 100


class OpenITIHidayaRepository(OpenITIFiqhRepository):
    """Persist al-Hidaya as its own work, pinned edition, and structural passages."""

    def _edition_payload(self, source: ParsedHidayaSource, work_id: str) -> dict[str, Any]:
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
                "editor, place, publication year, and edition number are unknown and intentionally not inferred. "
                f"The text records four volumes; madhhab: {source.madhhab}; author death: "
                f"{source.author_death_hijri} AH. The source questionnaire is unanswered and print collation "
                "is unverified. Source attribution: OpenITI, "
                f"{source.openiti_id}; pinned commit {source.commit}. SHA-256: {source.source_sha256}; "
                f"bytes: {source.source_bytes}. Source file: {BLOB_URL}. The suspected print colophon is "
                f"retained verbatim at source bytes {source.print_colophon['source_byte_start']} through "
                f"{source.print_colophon['source_byte_end_exclusive']} and requires manual review."
            ),
        }

    def _existing_passages(self, edition_id: str) -> dict[str, dict[str, Any]]:
        """Read every row in pages so an edition with 228 sections can be rerun safely."""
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
