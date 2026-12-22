from __future__ import annotations

from typing import Any

from app.knowledge.ingestion.openiti_bidayat import (
    BLOB_URL,
    LICENSE_NAME,
    LICENSE_URL,
    ParsedBidayatSource,
    validate_rights_decision_data,
)
from app.knowledge.ingestion.openiti_fiqh_repository import OpenITIFiqhRepository
from app.knowledge.ingestion.supabase_rest import SupabaseImportError


_PAGE_SIZE = 100


class OpenITIBidayatRepository(OpenITIFiqhRepository):
    """Persist the pinned Bidayat text as verbatim structural passages."""

    def __init__(
        self,
        *,
        supabase_url: str,
        secret_key: str,
        source: ParsedBidayatSource,
        rights_decision: dict[str, Any],
    ) -> None:
        self._rights_decision = validate_rights_decision_data(rights_decision, source)
        super().__init__(supabase_url=supabase_url, secret_key=secret_key)

    def _ensure_work(self, source: ParsedBidayatSource) -> str:
        expected = {
            "title": source.title,
            "original_title": source.title,
            "author_display": source.author,
            "language_code": "ar",
            "work_type": "fiqh",
        }
        rows = self._request("GET", "source_works", params={
            "select": ",".join(expected),
            "title": f"eq.{source.title}",
            "work_type": "eq.fiqh",
        })
        if len(rows) > 1:
            raise SupabaseImportError("Multiple matching Bidayat al-Mujtahid works exist; resolve them manually.")
        if rows:
            if any(rows[0].get(key) != value for key, value in expected.items()):
                raise SupabaseImportError("Matching Bidayat work metadata differs; no rows changed.")
            return str(rows[0]["id"])
        created = self._request(
            "POST", "source_works", json_body=expected, prefer="return=representation"
        )
        if len(created) != 1 or not created[0].get("id"):
            raise SupabaseImportError("Could not create or identify the Bidayat source work.")
        return str(created[0]["id"])

    def _edition_payload(self, source: ParsedBidayatSource, work_id: str) -> dict[str, Any]:
        decision = self._rights_decision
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
            "rights_holder": "OpenITI digital corpus; third-party edition rights are not independently asserted",
            "rights_status": "approved",
            "review_status": "pending",
            "publication_status": "draft",
            "review_notes": (
                "Human rights decision is required and supplied for this pinned source before this adapter can "
                "be constructed. CC BY-NC-SA 4.0 attribution, noncommercial, and share-alike conditions were "
                f"acknowledged for use scope {decision['use_scope']!r}. Decision basis: "
                f"{decision['decision_basis']}. Personal name, decision date, and external evidence URI were "
                "not provided and are intentionally not inferred. "
                f"Source attribution: OpenITI, {source.openiti_id}; commit {source.commit}; "
                f"SHA-256 {source.source_sha256}; source {BLOB_URL}; version YAML {source.yaml_uri}. "
                f"OpenITI records publisher {source.publisher}, place {source.place}; editor, year, and edition "
                "number remain unknown. Scientific review remains pending. No fiqh issues, claims, or evidence "
                "links are inferred or created. Source text is retained byte-for-byte in structural passages."
            ),
        }

    def _existing_passages(self, edition_id: str) -> dict[str, dict[str, Any]]:
        """Page through all rows so a 432-passage rerun stays idempotent."""
        result: dict[str, dict[str, Any]] = {}
        offset = 0
        while True:
            rows = self._request("GET", "source_passages", params={
                "select": "id,source_edition_id,passage_key,passage_type,language_code,original_text,locator,content_sha256",
                "source_edition_id": f"eq.{edition_id}",
                "order": "passage_key.asc",
                "limit": str(_PAGE_SIZE),
                "offset": str(offset),
            })
            for row in rows:
                key = row.get("passage_key")
                if not isinstance(key, str) or key in result:
                    raise SupabaseImportError("Database returned a missing or duplicate Bidayat passage key.")
                result[key] = row
            if len(rows) < _PAGE_SIZE:
                return result
            offset += _PAGE_SIZE
