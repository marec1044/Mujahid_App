from __future__ import annotations

from datetime import datetime, timezone
import json
from typing import Any

from app.knowledge.ingestion.quranenc_tafsir import RIGHTS_NOTE, TafsirSource
from app.knowledge.ingestion.supabase_rest import SupabaseImportError, SupabaseKnowledgeRepository


class QuranEncRepository(SupabaseKnowledgeRepository):
    """Write QuranEnc tafsir passages through the existing knowledge tables only."""

    def _assert_no_stale_passages(self, edition_id: str, current_keys: set[str]) -> None:
        existing_keys: set[str] = set()
        offset = 0
        page_size = 1000
        while True:
            page = self._request("GET", "source_passages", params={
                "select": "passage_key", "source_edition_id": f"eq.{edition_id}",
                "order": "passage_key.asc", "limit": str(page_size), "offset": str(offset)})
            existing_keys.update(str(row["passage_key"]) for row in page)
            if len(page) < page_size:
                break
            offset += len(page)
        stale = existing_keys - current_keys
        if stale:
            raise SupabaseImportError(
                f"This edition has {len(stale)} passage key(s) absent from the current QuranEnc source; "
                "resolve them manually before importing. No passage rows were changed."
            )

    def import_tafsir(self, source: TafsirSource, *, title: str, author: str) -> dict[str, int]:
        current_keys = {passage.passage_key for passage in source.passages}
        if len(current_keys) != len(source.passages):
            raise SupabaseImportError("The parsed source contains duplicate passage keys; no import was started.")
        work_rows = self._request("GET", "source_works", params={
            "select": "id,original_title,author_display,language_code", "title": f"eq.{title}",
            "work_type": "eq.tafsir"})
        if len(work_rows) > 1:
            raise SupabaseImportError(f"Multiple source works match {title}.")
        if work_rows:
            work = work_rows[0]
            if (work.get("original_title") != title or work.get("author_display") != author
                    or work.get("language_code") != "ar"):
                raise SupabaseImportError("The matching tafsir work metadata differs; resolve it before importing.")
            work_id = str(work_rows[0]["id"])
        else:
            created = self._request("POST", "source_works", json_body={
                "title": title, "original_title": title, "author_display": author,
                "language_code": "ar", "work_type": "tafsir"}, prefer="return=representation")
            if len(created) != 1 or not created[0].get("id"):
                raise SupabaseImportError("Could not create the source work.")
            work_id = str(created[0]["id"])
        edition_key = f"quranenc-{source.key}-{source.version.lower().replace('.', '-') }"
        rows = self._request("GET", "source_editions", params={
            "select": "id,content_checksum,rights_status,review_status,publication_status",
            "source_work_id": f"eq.{work_id}", "edition_key": f"eq.{edition_key}"})
        if len(rows) > 1:
            raise SupabaseImportError("Multiple editions match this work and version.")
        source_page = ("https://quranenc.com/ar/browse/arabic_moyassar/" if source.key == "arabic_moyassar"
                       else "https://quranenc.com/ar/browse/arabic_saadi")
        edition_meta = {
            "edition_title": f"{title} {source.version}", "publisher": "QuranEnc.com",
            "source_uri": source_page, "content_checksum": source.source_sha256,
            "license_name": "QuranEnc published republication terms; no written license asserted",
            "license_uri": "https://quranenc.com/ar/home/api",
            "rights_holder": "QuranEnc.com",
            "review_notes": RIGHTS_NOTE + f" QuranEnc API key: {source.key}; version: {source.version}. "
                            f"API edition metadata: {json.dumps(source.source_metadata, ensure_ascii=False, sort_keys=True)}. "
                            f"Fetched response SHA-256 values: {', '.join(source.raw_sha256)}."
        }
        if rows:
            edition_id = str(rows[0]["id"])
            if (rows[0].get("rights_status") in {"restricted", "denied"}
                    or rows[0].get("publication_status") == "archived"):
                raise SupabaseImportError(
                    "The matching edition is restricted, denied, or archived; "
                    "no passages were imported."
                )
            self._assert_no_stale_passages(edition_id, current_keys)
            self._request("PATCH", "source_editions", params={"id": f"eq.{edition_id}"},
                          json_body=edition_meta, prefer="return=minimal")
        else:
            editions = self._request("POST", "source_editions", json_body={
                "source_work_id": work_id, "edition_key": edition_key, **edition_meta,
                # A newly observed edition has permission confirmed, but still needs
                # its own scientific review and an explicit publication decision.
                "rights_status": "approved", "review_status": "pending", "publication_status": "draft",
            }, prefer="return=representation")
            if len(editions) != 1 or not editions[0].get("id"):
                raise SupabaseImportError("Could not create the source edition.")
            edition_id = str(editions[0]["id"])
            self._assert_no_stale_passages(edition_id, current_keys)
        now = datetime.now(timezone.utc).isoformat()
        runs = self._request("POST", "ingestion_runs", json_body={"source_edition_id": edition_id,
            "status": "running", "started_at": now, "records_seen": len(source.passages)},
            prefer="return=representation")
        if len(runs) != 1 or not runs[0].get("id"):
            raise SupabaseImportError("Could not create ingestion run.")
        run_id = str(runs[0]["id"])
        inserted = updated = skipped = 0
        try:
            for start in range(0, len(source.passages), 200):
                batch = source.passages[start:start + 200]
                keys = [p.passage_key for p in batch]
                prior_rows = self._request("GET", "source_passages", params={"select": "passage_key,content_sha256,original_text,locator",
                    "source_edition_id": f"eq.{edition_id}", "passage_key": "in.(" + ",".join(keys) + ")"})
                prior = {row["passage_key"]: row for row in prior_rows}
                changed = [p for p in batch if p.passage_key not in prior or
                           prior[p.passage_key].get("content_sha256") != p.content_sha256 or
                           prior[p.passage_key].get("original_text") != p.text or
                           prior[p.passage_key].get("locator") != p.locator]
                skipped += len(batch) - len(changed)
                if changed:
                    saved = self._request("POST", "source_passages?on_conflict=source_edition_id,passage_key",
                        json_body=[{"source_edition_id": edition_id, "passage_key": p.passage_key,
                                    "passage_type": "tafsir", "language_code": "ar", "original_text": p.text,
                                    "locator": p.locator, "content_sha256": p.content_sha256} for p in changed],
                        prefer="resolution=merge-duplicates,return=representation")
                    inserted += sum(p.passage_key not in prior for p in changed)
                    updated += sum(p.passage_key in prior for p in changed)
                    if len(saved) != len(changed):
                        raise SupabaseImportError("Database did not return every tafsir passage.")
            self._request("PATCH", "ingestion_runs", params={"id": f"eq.{run_id}"}, json_body={
                "status": "succeeded", "completed_at": datetime.now(timezone.utc).isoformat(),
                "records_inserted": inserted, "records_updated": updated, "records_skipped": skipped},
                prefer="return=minimal")
        except Exception:
            self._request("PATCH", "ingestion_runs", params={"id": f"eq.{run_id}"}, json_body={
                "status": "partial" if inserted or updated else "failed",
                "completed_at": datetime.now(timezone.utc).isoformat(), "records_inserted": inserted,
                "records_updated": updated, "records_skipped": skipped,
                "error_summary": [{"stage": "import", "type": "import_error"}]}, prefer="return=minimal")
            raise
        return {"seen": len(source.passages), "inserted": inserted, "updated": updated, "skipped": skipped}
