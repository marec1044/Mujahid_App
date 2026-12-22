from __future__ import annotations

from dataclasses import dataclass
from datetime import datetime, timezone
from typing import Any

import httpx

from app.knowledge.ingestion.tanzil_quran import ImportSummary, ParsedQuran

_BATCH_SIZE = 250
_SOURCE_TITLE = "القرآن الكريم"
_EDITION_KEY = "tanzil-uthmani-v1.1-hafs"
_SOURCE_URL = "https://tanzil.net/download/"
_LICENSE_URL = "https://creativecommons.org/licenses/by/3.0/"
_LICENSE_NAME = "CC BY 3.0; verbatim copying only under Tanzil terms"


class SupabaseImportError(RuntimeError):
    """A sanitized database error safe to show in command-line output."""


@dataclass(frozen=True)
class SupabaseReadPage:
    """Bounded read-only PostgREST page and optional exact filtered row count."""

    rows: list[dict[str, Any]]
    total_count: int | None


class SupabaseKnowledgeRepository:
    """Backend-only PostgREST adapter for the existing knowledge schema."""

    def __init__(
        self,
        *,
        supabase_url: str,
        secret_key: str,
        timeout_seconds: float = 30,
        client: Any | None = None,
        transport: httpx.BaseTransport | None = None,
    ):
        if not supabase_url.strip():
            raise ValueError("SUPABASE_URL is required for a database import.")
        if not secret_key.strip():
            raise ValueError("SUPABASE_SECRET_KEY is required for a database import.")
        self._base_url = supabase_url.rstrip("/") + "/rest/v1"
        if client is not None and transport is not None:
            raise ValueError("Pass either client or transport, not both.")
        self._client = client or httpx.Client(
            timeout=timeout_seconds,
            transport=transport,
            headers={
                "apikey": secret_key,
                "Accept-Profile": "knowledge",
                "Content-Profile": "knowledge",
            },
        )

    def close(self) -> None:
        self._client.close()

    def read_page(
        self,
        resource: str,
        *,
        params: dict[str, str],
        exact_count: bool = False,
    ) -> SupabaseReadPage:
        """Read one bounded PostgREST page and optionally require Content-Range count.

        This API is GET-only. It is shared by read-only snapshot/retrieval
        consumers; write behavior remains available only through the import API.
        """
        headers = {"Prefer": "count=exact"} if exact_count else None
        try:
            response = self._client.request(
                "GET", f"{self._base_url}/{resource}", params=params, headers=headers
            )
        except httpx.HTTPError as exc:
            raise SupabaseImportError(
                f"Supabase read failed ({type(exc).__name__}); credentials were not logged."
            ) from None
        if response.is_error:
            raise SupabaseImportError(
                f"Supabase returned HTTP {response.status_code} for knowledge.{resource}."
            )
        try:
            payload = response.json() if response.content else []
        except ValueError:
            raise SupabaseImportError("Supabase returned a non-JSON read response.") from None
        if not isinstance(payload, list) or any(not isinstance(row, dict) for row in payload):
            raise SupabaseImportError("Supabase read returned an unexpected page shape.")

        total_count: int | None = None
        content_range = response.headers.get("content-range", "")
        if "/" in content_range:
            total_text = content_range.rsplit("/", 1)[1]
            if total_text.isdigit():
                total_count = int(total_text)
        if exact_count and total_count is None:
            raise SupabaseImportError("Supabase did not return the requested exact read count.")
        return SupabaseReadPage(rows=payload, total_count=total_count)

    def _request(
        self,
        method: str,
        resource: str,
        *,
        params: dict[str, str] | None = None,
        json_body: Any | None = None,
        prefer: str | None = None,
    ) -> list[dict[str, Any]]:
        headers = {"Prefer": prefer} if prefer else None
        try:
            response = self._client.request(
                method,
                f"{self._base_url}/{resource}",
                params=params,
                json=json_body,
                headers=headers,
            )
        except httpx.HTTPError as exc:
            raise SupabaseImportError(
                f"Supabase request failed ({type(exc).__name__}); no response body or credentials were logged."
            ) from None
        if response.is_error:
            raise SupabaseImportError(
                f"Supabase returned HTTP {response.status_code} for knowledge.{resource.split('?')[0]}. "
                "Check that the knowledge schema is exposed and backend-only grants are configured."
            )
        if response.status_code == 204 or not response.content:
            return []
        try:
            payload = response.json()
        except ValueError:
            raise SupabaseImportError("Supabase returned a non-JSON response.") from None
        if isinstance(payload, list):
            return payload
        if isinstance(payload, dict):
            return [payload]
        raise SupabaseImportError("Supabase returned an unexpected response shape.")

    @staticmethod
    def _chunks(items: list[Any], size: int = _BATCH_SIZE):
        for start in range(0, len(items), size):
            yield items[start : start + size]

    def _ensure_edition(self, source: ParsedQuran) -> str:
        matches = self._request(
            "GET",
            "source_works",
            params={
                "select": "id",
                "title": f"eq.{_SOURCE_TITLE}",
                "work_type": "eq.quran",
            },
        )
        if len(matches) > 1:
            raise SupabaseImportError("Multiple matching Quran source works exist; resolve them before importing.")
        if matches:
            work_id = matches[0]["id"]
        else:
            created = self._request(
                "POST",
                "source_works",
                json_body={
                    "title": _SOURCE_TITLE,
                    "original_title": "القرآن الكريم",
                    "language_code": "ar",
                    "work_type": "quran",
                },
                prefer="return=representation",
            )
            if len(created) != 1 or not created[0].get("id"):
                raise SupabaseImportError("Could not create or identify the Quran source work.")
            work_id = created[0]["id"]

        edition_matches = self._request(
            "GET",
            "source_editions",
            params={
                "select": "id,content_checksum",
                "source_work_id": f"eq.{work_id}",
                "edition_key": f"eq.{_EDITION_KEY}",
            },
        )
        if len(edition_matches) > 1:
            raise SupabaseImportError("Multiple matching Tanzil editions exist; resolve them before importing.")

        if edition_matches:
            edition = edition_matches[0]
            edition_id = str(edition["id"])
            if edition.get("content_checksum") != source.source_sha256:
                self._request(
                    "PATCH",
                    "source_editions",
                    params={"id": f"eq.{edition_id}"},
                    json_body={
                        "content_checksum": source.source_sha256,
                        "rights_status": "pending",
                        "review_status": "pending",
                        "publication_status": "draft",
                        "review_notes": (
                            "Source checksum changed. Re-review the original file and rights before publication."
                        ),
                    },
                    prefer="return=minimal",
                )
            return edition_id

        editions = self._request(
            "POST",
            "source_editions?on_conflict=source_work_id,edition_key",
            json_body={
                "source_work_id": work_id,
                "edition_key": _EDITION_KEY,
                "edition_title": "Tanzil Uthmani (Hafs) v1.1",
                "publisher": "Tanzil Project",
                "publication_year": 2021,
                "source_uri": _SOURCE_URL,
                "content_checksum": source.source_sha256,
                "license_name": _LICENSE_NAME,
                "license_uri": _LICENSE_URL,
                "rights_holder": "Tanzil Project",
                "rights_status": "pending",
                "review_status": "pending",
                "publication_status": "draft",
                "review_notes": (
                    "Downloaded source must remain unchanged. Tanzil attribution and link are required. "
                    "Confirm distribution conditions for this product before approving rights."
                ),
            },
            prefer="resolution=merge-duplicates,return=representation",
        )
        if len(editions) != 1 or not editions[0].get("id"):
            raise SupabaseImportError("Could not create or identify the Tanzil source edition.")
        return str(editions[0]["id"])

    def _start_run(self, edition_id: str, seen: int) -> str:
        now = datetime.now(timezone.utc).isoformat()
        runs = self._request(
            "POST",
            "ingestion_runs",
            json_body={
                "source_edition_id": edition_id,
                "status": "running",
                "started_at": now,
                "records_seen": seen,
            },
            prefer="return=representation",
        )
        if len(runs) != 1 or not runs[0].get("id"):
            raise SupabaseImportError("Could not create the ingestion run record.")
        return str(runs[0]["id"])

    def _finish_run(
        self,
        run_id: str,
        *,
        status: str,
        inserted: int,
        updated: int,
        skipped: int,
        error_summary: list[dict[str, str]] | None = None,
    ) -> None:
        self._request(
            "PATCH",
            "ingestion_runs",
            params={"id": f"eq.{run_id}"},
            json_body={
                "status": status,
                "completed_at": datetime.now(timezone.utc).isoformat(),
                "records_inserted": inserted,
                "records_updated": updated,
                "records_skipped": skipped,
                "error_summary": error_summary or [],
            },
            prefer="return=minimal",
        )

    def _existing_passages(self, edition_id: str, passage_keys: list[str]) -> dict[str, dict[str, Any]]:
        encoded_in = "(" + ",".join(passage_keys) + ")"
        rows = self._request(
            "GET",
            "source_passages",
            params={
                "select": "id,passage_key,content_sha256",
                "source_edition_id": f"eq.{edition_id}",
                "passage_key": f"in.{encoded_in}",
            },
        )
        return {str(row["passage_key"]): row for row in rows}

    def import_quran(self, source: ParsedQuran) -> ImportSummary:
        edition_id = self._ensure_edition(source)
        run_id = self._start_run(edition_id, len(source.verses))
        inserted = updated = skipped = 0
        try:
            for verses in self._chunks(list(source.verses)):
                prior = self._existing_passages(edition_id, [verse.passage_key for verse in verses])
                changed = [
                    verse
                    for verse in verses
                    if verse.passage_key not in prior
                    or prior[verse.passage_key].get("content_sha256") != verse.content_sha256
                ]
                skipped += len(verses) - len(changed)
                passage_ids = {
                    key: str(row["id"])
                    for key, row in prior.items()
                    if key not in {verse.passage_key for verse in changed}
                }
                if changed:
                    passage_rows = self._request(
                        "POST",
                        "source_passages?on_conflict=source_edition_id,passage_key",
                        json_body=[
                            {
                                "source_edition_id": edition_id,
                                "passage_key": verse.passage_key,
                                "passage_type": "quran",
                                "language_code": "ar",
                                "original_text": verse.text,
                                "locator": {
                                    "surah_number": verse.surah_number,
                                    "ayah_number": verse.ayah_number,
                                },
                                "content_sha256": verse.content_sha256,
                            }
                            for verse in changed
                        ],
                        prefer="resolution=merge-duplicates,return=representation",
                    )
                    for row in passage_rows:
                        passage_ids[str(row["passage_key"])] = str(row["id"])
                    for verse in changed:
                        if verse.passage_key in prior:
                            updated += 1
                        else:
                            inserted += 1

                if len(passage_ids) != len(verses):
                    raise SupabaseImportError("The database did not return all verse passage identifiers.")
                self._request(
                    "POST",
                    "quran_passage_metadata?on_conflict=source_edition_id,surah_number,ayah_number",
                    json_body=[
                        {
                            "passage_id": passage_ids[verse.passage_key],
                            "source_edition_id": edition_id,
                            "passage_type": "quran",
                            "surah_number": verse.surah_number,
                            "ayah_number": verse.ayah_number,
                        }
                        for verse in verses
                    ],
                    prefer="resolution=merge-duplicates,return=minimal",
                )

                # Persist progress so an interrupted multi-request REST import is visible.
                self._request(
                    "PATCH",
                    "ingestion_runs",
                    params={"id": f"eq.{run_id}"},
                    json_body={
                        "records_inserted": inserted,
                        "records_updated": updated,
                        "records_skipped": skipped,
                    },
                    prefer="return=minimal",
                )
        except Exception as exc:
            self._finish_run(
                run_id,
                status="partial" if inserted or updated else "failed",
                inserted=inserted,
                updated=updated,
                skipped=skipped,
                error_summary=[{"stage": "import", "type": type(exc).__name__}],
            )
            if isinstance(exc, SupabaseImportError):
                raise
            raise SupabaseImportError(
                f"Quran import failed ({type(exc).__name__}); the ingestion run was marked for review."
            ) from None

        self._finish_run(
            run_id,
            status="succeeded",
            inserted=inserted,
            updated=updated,
            skipped=skipped,
        )
        return ImportSummary(
            source_sha256=source.source_sha256,
            verses_seen=len(source.verses),
            verses_inserted=inserted,
            verses_updated=updated,
            verses_skipped=skipped,
            dry_run=False,
        )
