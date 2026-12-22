from __future__ import annotations

from datetime import datetime, timezone
import threading

from app.knowledge.ingestion.open_hadith_bukhari import ParsedBukhari, RIGHTS_NOTE
from app.knowledge.ingestion.supabase_rest import SupabaseImportError, SupabaseKnowledgeRepository


WORK_TITLE = "صحيح البخاري"
WORK_AUTHOR = "محمد بن إسماعيل البخاري"
EDITION_KEY = "open-hadith-data-bukhari-v0-1-0"

_PREFLIGHT_COLUMNS = {
    "source_works": "id,title,original_title,author_display,language_code,work_type",
    "source_editions": "id,source_work_id,edition_key,edition_title,publisher,source_uri,content_checksum,license_name,license_uri,rights_holder,rights_status,review_status,publication_status,review_notes",
    "source_passages": "id,source_edition_id,passage_key,passage_type,language_code,original_text,locator,content_sha256",
    "ingestion_runs": "id,source_edition_id,status,started_at,completed_at,records_seen,records_inserted,records_updated,records_skipped,error_summary,created_at",
}
_IMPORT_LOCK = threading.Lock()


class OpenHadithRepository(SupabaseKnowledgeRepository):
    """Persist pinned Open Hadith records using existing knowledge tables."""

    def preflight(self) -> None:
        """Check API access and projected schema before creating any rows.

        This is read-only. It verifies exposure, readable columns, and SELECT
        access; it cannot prove INSERT/UPDATE grants without performing writes.
        """
        for table, columns in _PREFLIGHT_COLUMNS.items():
            try:
                self._request("GET", table, params={"select": columns, "limit": "0"})
            except SupabaseImportError as exc:
                raise SupabaseImportError(
                    f"Read-only preflight failed for knowledge.{table}; no importer rows were created. "
                    "Check schema exposure, required columns, and backend SELECT grants. "
                    "Write permissions are not tested by preflight."
                ) from exc

    def _ensure_work(self) -> str:
        rows = self._request("GET", "source_works", params={
            "select": "id,title,original_title,author_display,language_code,work_type",
            "title": f"eq.{WORK_TITLE}", "work_type": "eq.hadith",
        })
        if len(rows) > 1:
            raise SupabaseImportError("Multiple matching Bukhari source works exist; resolve them before importing.")
        if rows:
            row = rows[0]
            if (row.get("original_title") != WORK_TITLE or row.get("author_display") != WORK_AUTHOR
                    or row.get("language_code") != "ar"):
                raise SupabaseImportError("Matching Bukhari work metadata differs; resolve it before importing.")
            return str(row["id"])
        created = self._request("POST", "source_works", json_body={
            "title": WORK_TITLE, "original_title": WORK_TITLE, "author_display": WORK_AUTHOR,
            "language_code": "ar", "work_type": "hadith",
        }, prefer="return=representation")
        if len(created) != 1 or not created[0].get("id"):
            raise SupabaseImportError("Could not create the Bukhari source work.")
        return str(created[0]["id"])

    def _ensure_edition(self, source: ParsedBukhari, work_id: str) -> str:
        rows = self._request("GET", "source_editions", params={
            "select": "id,content_checksum,rights_status,review_status,publication_status",
            "source_work_id": f"eq.{work_id}", "edition_key": f"eq.{EDITION_KEY}",
        })
        if len(rows) > 1:
            raise SupabaseImportError("Multiple matching Open Hadith v0.1.0 editions exist.")
        notes = (
            RIGHTS_NOTE + " Repository owner attribution: samt-qa / open-hadith-data. "
            f"Release: v0.1.0 ({source.release_version}). Repository: "
            "https://github.com/samt-qa/open-hadith-data. Data path: jsonl/bukhari.jsonl.gz. "
            f"Compressed data SHA-256: {source.data_sha256}. Manifest SHA-256: {source.manifest_sha256}. "
            f"Release archive SHA-256: {source.archive_sha256}. "
            "The reported oral permission is not represented as a written license."
        )
        edition_data = {
            "edition_title": "Open Hadith Data v0.1.0 - Sahih al-Bukhari (Shamela source ID 1681)",
            # The release identifies Shamela 1681 but does not establish the print publisher.
            "publisher": None,
            "source_uri": "https://github.com/samt-qa/open-hadith-data/releases/tag/v0.1.0",
            "content_checksum": source.data_sha256,
            "license_name": "Oral reuse permission reported by Mujahid team lead, conditional on attribution; no written license supplied",
            "license_uri": "https://github.com/samt-qa/open-hadith-data/blob/v0.1.0/LICENSE-DATA.md",
            "rights_holder": "samt-qa / open-hadith-data repository owners (permission reported orally)",
            "rights_status": "approved",
            "review_status": "pending",
            "publication_status": "draft",
            "review_notes": notes,
        }
        if rows:
            existing = rows[0]
            edition_id = str(existing["id"])
            if existing.get("rights_status") != "approved":
                raise SupabaseImportError(
                    "The matching edition does not have approved rights status; resolve it manually before import."
                )
            if existing.get("review_status") == "rejected":
                raise SupabaseImportError("The matching edition was rejected; resolve it manually before import.")
            if existing.get("publication_status") in {"published", "archived"}:
                raise SupabaseImportError(
                    "The matching edition is published or archived; importer will not modify its passages."
                )
            if existing.get("content_checksum") != source.data_sha256:
                raise SupabaseImportError("The existing edition checksum differs from pinned v0.1.0; resolve manually.")
            # Keep any manually reviewed rights/review/publication state and notes.
            return edition_id
        created = self._request("POST", "source_editions", json_body={
            "source_work_id": work_id, "edition_key": EDITION_KEY, **edition_data,
        }, prefer="return=representation")
        if len(created) != 1 or not created[0].get("id"):
            raise SupabaseImportError("Could not create the Open Hadith edition.")
        edition_id = str(created[0]["id"])
        return edition_id

    def _validate_existing_passages(self, edition_id: str, source: ParsedBukhari) -> None:
        expected = {record.passage_key: record for record in source.records}
        existing: dict[str, dict] = {}
        offset = 0
        while True:
            page = self._request("GET", "source_passages", params={
                "select": "passage_key,passage_type,language_code,content_sha256,original_text,locator",
                "source_edition_id": f"eq.{edition_id}",
                "order": "passage_key.asc", "limit": "1000", "offset": str(offset),
            })
            for row in page:
                key = row.get("passage_key")
                if key in existing:
                    raise SupabaseImportError("Database returned a duplicate stable passage key.")
                existing[key] = row
            if len(page) < 1000:
                break
            offset += len(page)
        stale = set(existing) - set(expected)
        if stale:
            raise SupabaseImportError(
                f"Edition has {len(stale)} passage keys absent from the pinned release; resolve manually."
            )
        conflicts = [key for key, row in existing.items() if (
            row.get("passage_type") != "hadith"
            or row.get("language_code") != "ar"
            or row.get("content_sha256") != expected[key].content_sha256
            or row.get("original_text") != expected[key].text
            or row.get("locator") != expected[key].locator
        )]
        if conflicts:
            raise SupabaseImportError(
                f"{len(conflicts)} existing passage(s) differ from the pinned release; resolve manually."
            )

    def _assert_no_unresolved_runs(self, edition_id: str) -> None:
        runs = self._request("GET", "ingestion_runs", params={
            "select": "id,status,started_at,records_seen,records_inserted,records_updated,records_skipped",
            "source_edition_id": f"eq.{edition_id}",
            "status": "in.(queued,running)",
            "order": "created_at.asc", "limit": "20",
        })
        if runs:
            statuses = ", ".join(sorted({str(run.get("status")) for run in runs}))
            raise SupabaseImportError(
                f"The edition has {len(runs)} unresolved ingestion run(s) ({statuses}); "
                "inspect their stored passage keys and counters before starting another run."
            )

    def import_bukhari(self, source: ParsedBukhari) -> dict[str, int]:
        if not _IMPORT_LOCK.acquire(blocking=False):
            raise SupabaseImportError("Another Bukhari import is running in this process; refusing concurrent execution.")
        try:
            return self._import_bukhari_locked(source)
        finally:
            _IMPORT_LOCK.release()

    def _import_bukhari_locked(self, source: ParsedBukhari) -> dict[str, int]:
        if len({record.passage_key for record in source.records}) != len(source.records):
            raise SupabaseImportError("Parsed source contains duplicate passage keys.")
        self.preflight()
        work_id = self._ensure_work()
        edition_id = self._ensure_edition(source, work_id)
        self._assert_no_unresolved_runs(edition_id)
        self._validate_existing_passages(edition_id, source)
        now = datetime.now(timezone.utc).isoformat()
        runs = self._request("POST", "ingestion_runs", json_body={
            "source_edition_id": edition_id, "status": "running", "started_at": now,
            "records_seen": len(source.records),
        }, prefer="return=representation")
        if len(runs) != 1 or not runs[0].get("id"):
            raise SupabaseImportError("Could not create ingestion run.")
        run_id = str(runs[0]["id"])
        inserted = updated = skipped = 0
        try:
            for start in range(0, len(source.records), 200):
                batch = source.records[start:start + 200]
                keys = [record.passage_key for record in batch]
                prior_rows = self._request("GET", "source_passages", params={
                    "select": "passage_key,passage_type,language_code,content_sha256,original_text,locator",
                    "source_edition_id": f"eq.{edition_id}",
                    "passage_key": "in.(" + ",".join(keys) + ")",
                })
                prior = {row["passage_key"]: row for row in prior_rows}
                conflicts = [record.passage_key for record in batch if record.passage_key in prior and (
                    prior[record.passage_key].get("passage_type") != "hadith"
                    or prior[record.passage_key].get("language_code") != "ar"
                    or prior[record.passage_key].get("content_sha256") != record.content_sha256
                    or prior[record.passage_key].get("original_text") != record.text
                    or prior[record.passage_key].get("locator") != record.locator
                )]
                if conflicts:
                    raise SupabaseImportError(
                        "Existing passage content differs from the pinned source for "
                        f"{len(conflicts)} stable key(s); no existing passage will be overwritten."
                    )
                changed = [record for record in batch if record.passage_key not in prior]
                skipped += len(batch) - len(changed)
                if changed:
                    saved = self._request("POST", "source_passages?on_conflict=source_edition_id,passage_key",
                        json_body=[{
                            "source_edition_id": edition_id,
                            "passage_key": record.passage_key,
                            "passage_type": "hadith",
                            "language_code": "ar",
                            "original_text": record.text,
                            "locator": record.locator,
                            "content_sha256": record.content_sha256,
                        } for record in changed],
                        prefer="resolution=ignore-duplicates,return=representation")
                    expected_by_key = {record.passage_key: record for record in changed}
                    returned_by_key = {row.get("passage_key"): row for row in saved}
                    if set(returned_by_key) != set(expected_by_key):
                        raise SupabaseImportError(
                            "Database response did not confirm every expected hadith passage key."
                        )
                    for key, row in returned_by_key.items():
                        record = expected_by_key[key]
                        if (row.get("passage_type") != "hadith"
                                or row.get("language_code") != "ar"
                                or row.get("original_text") != record.text
                                or row.get("content_sha256") != record.content_sha256
                                or row.get("locator") != record.locator):
                            raise SupabaseImportError(
                                "Database response differs from the expected source passage; import is not complete."
                            )
                    inserted += sum(record.passage_key not in prior for record in changed)
                self._request("PATCH", "ingestion_runs", params={"id": f"eq.{run_id}"}, json_body={
                    "records_inserted": inserted, "records_updated": updated, "records_skipped": skipped,
                }, prefer="return=minimal")
        except Exception as exc:
            try:
                self._request("PATCH", "ingestion_runs", params={"id": f"eq.{run_id}"}, json_body={
                    "status": "partial" if inserted or updated else "failed",
                    "completed_at": datetime.now(timezone.utc).isoformat(),
                    "records_inserted": inserted, "records_updated": updated, "records_skipped": skipped,
                    "error_summary": [{"stage": "import", "type": type(exc).__name__}],
                }, prefer="return=minimal")
            except Exception as status_exc:
                raise SupabaseImportError(
                    f"Import failed ({type(exc).__name__}) after run {run_id} started; "
                    f"updating its status also failed ({type(status_exc).__name__}). "
                    "Inspect the run and stored passage keys before retrying."
                ) from None
            if isinstance(exc, SupabaseImportError):
                raise
            raise SupabaseImportError(
                f"Import failed ({type(exc).__name__}); run {run_id} was marked for review."
            ) from None
        if inserted + updated + skipped != len(source.records):
            raise SupabaseImportError("Import counters do not account for every source record; run is not successful.")
        try:
            self._request("PATCH", "ingestion_runs", params={"id": f"eq.{run_id}"}, json_body={
                "status": "succeeded", "completed_at": datetime.now(timezone.utc).isoformat(),
                "records_inserted": inserted, "records_updated": updated, "records_skipped": skipped,
            }, prefer="return=minimal")
        except Exception as exc:
            raise SupabaseImportError(
                f"All passage batches were verified, but run {run_id} could not be marked succeeded "
                f"({type(exc).__name__}); inspect the stored rows and run before retrying."
            ) from None
        return {"seen": len(source.records), "inserted": inserted, "updated": updated, "skipped": skipped}
