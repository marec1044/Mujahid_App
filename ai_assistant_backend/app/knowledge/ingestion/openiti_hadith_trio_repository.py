from __future__ import annotations

from collections import Counter
from datetime import datetime, timezone
import hashlib
import threading
from typing import Any

from app.knowledge.ingestion.openiti_hadith_trio import BOOKS, ParsedBook, Passage
from app.knowledge.ingestion.supabase_rest import SupabaseImportError, SupabaseKnowledgeRepository


WORK_TYPE = "hadith"
PASSAGE_TYPE = "hadith"
BATCH_SIZE = 100
_LOCK = threading.Lock()


class OpenITIHadithTrioRepository(SupabaseKnowledgeRepository):
    """Import pinned OpenITI source text to the existing knowledge schema only."""

    def preflight(self) -> None:
        columns = {
            "source_works": "id,title,original_title,author_display,language_code,work_type",
            "source_editions": (
                "id,source_work_id,edition_key,edition_title,publisher,editor_or_verifier,publication_year,"
                "source_uri,content_checksum,license_name,license_uri,rights_holder,rights_status,review_status,"
                "publication_status,review_notes"
            ),
            "source_passages": "id,source_edition_id,passage_key,passage_type,language_code,original_text,locator,content_sha256",
            "hadith_metadata": "passage_id,source_edition_id,passage_type,numbering_scheme,hadith_number,alternate_numbers,book_reference,chapter_reference,narrator_text",
            "ingestion_runs": "id,source_edition_id,status,started_at,completed_at,records_seen,records_inserted,records_updated,records_skipped,error_summary,created_at",
        }
        for table, select in columns.items():
            try:
                self._request("GET", table, params={"select": select, "limit": "0"})
            except SupabaseImportError as exc:
                raise SupabaseImportError(f"Read-only preflight failed for knowledge.{table}; no import rows written.") from exc

    @staticmethod
    def _work_data(book: ParsedBook) -> dict[str, str]:
        title = book.book.title
        author = book.book.author
        for line in book.metadata_bytes.decode("utf-8").splitlines():
            if line.startswith("#META# 020.BookTITLE") and "::" in line:
                source_title = line.split("::", 1)[1].strip()
                if source_title and source_title != "NODATA":
                    title = source_title
            elif line.startswith("#META# 010.AuthorNAME") and "::" in line:
                author = line.split("::", 1)[1].strip()
        return {"title": title, "original_title": title, "author_display": author,
                "language_code": "ar", "work_type": WORK_TYPE}

    def _ensure_work(self, book: ParsedBook) -> str:
        expected = self._work_data(book)
        rows = self._request("GET", "source_works", params={
            "select": "id," + ",".join(expected), "title": f"eq.{expected['title']}", "work_type": f"eq.{WORK_TYPE}"
        })
        if len(rows) > 1:
            raise SupabaseImportError(f"Multiple source_works match {book.book.openiti_id}; refusing ambiguous import.")
        if rows:
            if any(rows[0].get(k) != v for k, v in expected.items()):
                raise SupabaseImportError(f"Existing work metadata differs for {book.book.openiti_id}; no overwrite.")
            return str(rows[0]["id"])
        created = self._request("POST", "source_works", json_body=expected, prefer="return=representation")
        if len(created) == 1 and created[0].get("id"):
            return str(created[0]["id"])
        raise SupabaseImportError(f"Could not safely create source work {book.book.openiti_id}.")

    @staticmethod
    def _edition_data(book: ParsedBook, work_id: str) -> dict[str, Any]:
        edition = book.book.edition
        publisher = "Dar al-Falaq, Riyadh" if book.book.key == "bulugh_al_maram" else (
            "Dar al-Bashaer al-Islamiyya, Beirut" if book.book.key == "adab_al_mufrad" else "Muassasat al-Risala, Beirut")
        editor = "Samir b. Amin al-Zuhairi" if book.book.key == "bulugh_al_maram" else (
            "Muhammad Fuad Abd al-Baqi" if book.book.key == "adab_al_mufrad" else "Shuayb al-Arnaut")
        year = 1989 if book.book.key == "adab_al_mufrad" else (1998 if book.book.key == "riyad_al_salihin" else None)
        key = f"openiti:{book.book.openiti_id}@{book.book.commit}"
        return {
            "source_work_id": work_id,
            "edition_key": key,
            "edition_title": f"{edition}; OpenITI {book.book.openiti_id}",
            "publisher": publisher,
            "editor_or_verifier": editor,
            "publication_year": year,
            "source_uri": book.book.raw_url,
            "content_checksum": book.source_sha256,
            "license_name": "CC BY-NC-SA 4.0 (OpenITI corpus release)",
            "license_uri": "https://creativecommons.org/licenses/by-nc-sa/4.0/",
            "rights_holder": "OpenITI corpus contributors; original historical works are public domain per OpenITI copyright policy",
            "rights_status": "approved",
            "review_status": "pending",
            "publication_status": "draft",
            "review_notes": (
                "OpenITI documentation states corpus releases are CC BY-NC-SA 4.0; version-specific YAML at the pinned "
                "commit records paratext cleaning for this selected text. Conditions: attribute OpenITI, the source URI, "
                "author and edition; indicate changes; non-commercial use only; share adaptations under CC BY-NC-SA 4.0. "
                "Scientific review remains pending and publication remains draft. No RAG release is performed by this importer. "
                f"Pinned repository=OpenITI/{book.book.repository}; commit={book.book.commit}; path={book.book.relative_path}; "
                f"source_sha256={book.source_sha256}; bytes={len(book.raw)}. Text and numbering are stored verbatim."
            ),
        }

    def _ensure_edition(self, book: ParsedBook, work_id: str) -> str:
        expected = self._edition_data(book, work_id)
        selection = "id," + ",".join(expected)
        filters = {"source_work_id": f"eq.{work_id}", "edition_key": f"eq.{expected['edition_key']}"}
        rows = self._request("GET", "source_editions", params={"select": selection, **filters})
        if len(rows) > 1:
            raise SupabaseImportError("Duplicate editions match the pinned source; no rows changed.")
        if rows:
            prior = rows[0]
            protected = ("edition_title", "publisher", "editor_or_verifier", "publication_year", "source_uri",
                         "content_checksum", "license_name", "license_uri", "rights_holder")
            if any(prior.get(k) != expected.get(k) for k in protected):
                raise SupabaseImportError(f"Existing edition metadata/checksum differs for {book.book.key}; no overwrite.")
            if prior.get("rights_status") in {"restricted", "denied"}:
                raise SupabaseImportError("Existing edition rights are restricted/denied; refusing import.")
            if prior.get("review_status") == "rejected" or prior.get("publication_status") in {"published", "archived"}:
                raise SupabaseImportError("Existing edition is rejected/published/archived; refusing to alter it.")
            if prior.get("rights_status") in {"pending", "unknown"}:
                self._request("PATCH", "source_editions", params={"id": f"eq.{prior['id']}"},
                              json_body={"rights_status": "approved", "review_notes": expected["review_notes"]},
                              prefer="return=minimal")
            return str(prior["id"])
        created = self._request("POST", "source_editions?on_conflict=source_work_id,edition_key",
                                json_body=expected, prefer="resolution=ignore-duplicates,return=representation")
        if len(created) == 1 and created[0].get("id"):
            return str(created[0]["id"])
        rows = self._request("GET", "source_editions", params={"select": selection, **filters})
        if len(rows) == 1 and all(rows[0].get(k) == v for k, v in expected.items()):
            return str(rows[0]["id"])
        raise SupabaseImportError(f"Could not safely identify edition {book.book.key}.")

    def _load_passages(self, edition_id: str) -> dict[str, dict[str, Any]]:
        found: dict[str, dict[str, Any]] = {}
        offset = 0
        while True:
            rows = self._request("GET", "source_passages", params={
                "select": "id,source_edition_id,passage_key,passage_type,language_code,original_text,locator,content_sha256",
                "source_edition_id": f"eq.{edition_id}", "order": "passage_key.asc", "limit": str(BATCH_SIZE), "offset": str(offset),
            })
            for row in rows:
                key = row.get("passage_key")
                if not isinstance(key, str) or key in found:
                    raise SupabaseImportError("Existing passage keys are missing or duplicated.")
                found[key] = row
            if len(rows) < BATCH_SIZE:
                return found
            offset += len(rows)

    @staticmethod
    def _passage_payload(edition_id: str, p: Passage) -> dict[str, Any]:
        return {"source_edition_id": edition_id, "passage_key": p.passage_key,
                "passage_type": p.passage_type, "language_code": "ar", "original_text": p.original_text,
                "locator": p.locator, "content_sha256": p.content_sha256}

    @classmethod
    def _matches(cls, row: dict[str, Any], edition_id: str, p: Passage) -> bool:
        return all(row.get(k) == v for k, v in cls._passage_payload(edition_id, p).items())

    def _write_passages(self, edition_id: str, book: ParsedBook) -> tuple[dict[str, str], int, int]:
        wanted = {p.passage_key: p for p in book.passages}
        existing = self._load_passages(edition_id)
        if set(existing) - set(wanted):
            raise SupabaseImportError("Edition has passage keys absent from this pinned source; refusing deletes/updates.")
        for key, row in existing.items():
            if not self._matches(row, edition_id, wanted[key]):
                raise SupabaseImportError(f"Existing passage {key} differs from pinned text; refusing overwrite.")
        missing = [p for p in book.passages if p.passage_key not in existing]
        for start in range(0, len(missing), BATCH_SIZE):
            batch = missing[start:start + BATCH_SIZE]
            saved = self._request("POST", "source_passages?on_conflict=source_edition_id,passage_key",
                                  json_body=[self._passage_payload(edition_id, p) for p in batch],
                                  prefer="resolution=ignore-duplicates,return=representation")
            if len(saved) != len(batch):
                existing = self._load_passages(edition_id)
            else:
                existing.update({r["passage_key"]: r for r in saved})
            for p in batch:
                row = existing.get(p.passage_key)
                if row is None or not self._matches(row, edition_id, p):
                    raise SupabaseImportError("Inserted passage could not be verified exactly; inspect partial run.")
        return {k: str(v["id"]) for k, v in existing.items()}, len(missing), len(existing) - len(missing)

    @staticmethod
    def _hadith_metadata_rows(book: ParsedBook, edition_id: str, passage_ids: dict[str, str]) -> list[dict[str, Any]]:
        numbered = [p for p in book.passages if p.hadith_number is not None]
        frequencies = Counter(p.hadith_number for p in numbered)
        # A database uniqueness rule covers (edition, numbering scheme, number).
        # Keep duplicate source numbers verbatim in locator but omit ambiguous metadata rows.
        return [{
            "passage_id": passage_ids[p.passage_key], "source_edition_id": edition_id,
            "passage_type": "hadith", "numbering_scheme": f"OpenITI:{book.book.openiti_id}:source_heading_number",
            "hadith_number": p.hadith_number, "alternate_numbers": [],
            "book_reference": book.book.title, "chapter_reference": p.locator.get("chapter_reference"),
            "narrator_text": None,
        } for p in numbered if frequencies[p.hadith_number] == 1 and p.passage_type == "hadith"]

    def _ensure_hadith_metadata(self, book: ParsedBook, edition_id: str, passage_ids: dict[str, str]) -> tuple[int, int]:
        expected = self._hadith_metadata_rows(book, edition_id, passage_ids)
        rows = []
        offset = 0
        while True:
            page = self._request("GET", "hadith_metadata", params={
                "select": "passage_id,source_edition_id,passage_type,numbering_scheme,hadith_number,alternate_numbers,book_reference,chapter_reference,narrator_text",
                "source_edition_id": f"eq.{edition_id}", "limit": str(BATCH_SIZE), "offset": str(offset),
            })
            rows.extend(page)
            if len(page) < BATCH_SIZE:
                break
            offset += len(page)
        by_id = {r.get("passage_id"): r for r in rows}
        if len(by_id) != len(rows):
            raise SupabaseImportError("Duplicate hadith metadata identities returned.")
        exp = {r["passage_id"]: r for r in expected}
        if set(by_id) - set(exp):
            raise SupabaseImportError("Unexpected hadith_metadata rows exist; refusing changes.")
        for pid, row in by_id.items():
            if any(row.get(k) != v for k, v in exp[pid].items()):
                raise SupabaseImportError("Existing hadith numbering differs; refusing updates.")
        missing = [r for r in expected if r["passage_id"] not in by_id]
        for start in range(0, len(missing), BATCH_SIZE):
            batch = missing[start:start + BATCH_SIZE]
            if batch:
                self._request("POST", "hadith_metadata?on_conflict=passage_id", json_body=batch,
                              prefer="resolution=ignore-duplicates,return=minimal")
        if missing:
            # Read back the full metadata collection and verify every intended row.
            check = []
            offset = 0
            while True:
                page = self._request("GET", "hadith_metadata", params={
                    "select": "passage_id,source_edition_id,passage_type,numbering_scheme,hadith_number,alternate_numbers,book_reference,chapter_reference,narrator_text",
                    "source_edition_id": f"eq.{edition_id}", "limit": str(BATCH_SIZE), "offset": str(offset),
                })
                check.extend(page)
                if len(page) < BATCH_SIZE:
                    break
                offset += len(page)
            check_by_id = {r.get("passage_id"): r for r in check}
            if any(pid not in check_by_id or any(check_by_id[pid].get(k) != v for k, v in row.items())
                   for row in missing for pid in (row["passage_id"],)):
                raise SupabaseImportError("Hadith metadata write did not verify exactly.")
        return len(missing), len(expected) - len(missing)

    def _run(self, edition_id: str, count: int) -> str:
        rows = self._request("POST", "ingestion_runs", json_body={
            "source_edition_id": edition_id, "status": "running",
            "started_at": datetime.now(timezone.utc).isoformat(), "records_seen": count,
        }, prefer="return=representation")
        if len(rows) != 1 or not rows[0].get("id"):
            raise SupabaseImportError("Could not create ingestion_run.")
        return str(rows[0]["id"])

    def verify_book(self, book: ParsedBook, result: dict[str, Any]) -> dict[str, Any]:
        editions = self._request("GET", "source_editions", params={
            "select": "id,source_work_id,content_checksum,rights_status,review_status,publication_status",
            "id": f"eq.{result['edition_id']}", "limit": "2",
        })
        if len(editions) != 1 or editions[0].get("content_checksum") != book.source_sha256 \
                or editions[0].get("rights_status") != "approved" \
                or editions[0].get("review_status") != "pending" \
                or editions[0].get("publication_status") != "draft":
            raise SupabaseImportError("Independent Cloud readback found unexpected edition checksum/status.")
        works = self._request("GET", "source_works", params={
            "select": "id,title,work_type", "id": f"eq.{editions[0]['source_work_id']}", "limit": "2",
        })
        if len(works) != 1 or works[0].get("work_type") != WORK_TYPE:
            raise SupabaseImportError("Independent Cloud readback found a missing/mislinked source work.")
        stored = self._load_passages(result["edition_id"])
        expected = {p.passage_key: p for p in book.passages}
        if set(stored) != set(expected):
            raise SupabaseImportError("Independent Cloud readback has a different passage key set.")
        for key, passage in expected.items():
            if not self._matches(stored[key], result["edition_id"], passage):
                raise SupabaseImportError(f"Cloud readback content/hash mismatch for {key}.")
        runs = self._request("GET", "ingestion_runs", params={
            "select": "id,source_edition_id,status,records_seen,records_inserted,records_updated,records_skipped",
            "id": f"eq.{result['ingestion_run_id']}", "limit": "2",
        })
        if len(runs) != 1 or runs[0].get("status") != "succeeded" \
                or runs[0].get("source_edition_id") != result["edition_id"] \
                or runs[0].get("records_seen") != len(book.passages):
            raise SupabaseImportError("Independent Cloud readback did not confirm a successful ingestion run.")
        metadata = self._request("GET", "hadith_metadata", params={
            "select": "passage_id", "source_edition_id": f"eq.{result['edition_id']}", "limit": "1",
        })
        return {"work_id": works[0]["id"], "edition_id": editions[0]["id"],
                "passage_count": len(stored), "source_sha256": book.source_sha256,
                "ingestion_run_id": result["ingestion_run_id"], "run_status": runs[0]["status"],
                "rights_status": editions[0]["rights_status"], "review_status": editions[0]["review_status"],
                "publication_status": editions[0]["publication_status"],
                "hadith_metadata_present": bool(metadata)}

    def import_book(self, book: ParsedBook) -> dict[str, Any]:
        if not _LOCK.acquire(blocking=False):
            raise SupabaseImportError("Another OpenITI trio import is running in this process.")
        run_id = None
        inserted = skipped = 0
        try:
            self.preflight()
            work_id = self._ensure_work(book)
            edition_id = self._ensure_edition(book, work_id)
            run_id = self._run(edition_id, len(book.passages))
            try:
                passage_ids, inserted, skipped = self._write_passages(edition_id, book)
                meta_inserted, meta_skipped = self._ensure_hadith_metadata(book, edition_id, passage_ids)
                self._request("PATCH", "ingestion_runs", params={"id": f"eq.{run_id}"}, json_body={
                    "status": "succeeded", "completed_at": datetime.now(timezone.utc).isoformat(),
                    "records_inserted": inserted, "records_updated": 0, "records_skipped": skipped,
                    "error_summary": [],
                }, prefer="return=minimal")
            except Exception as exc:
                try:
                    self._request("PATCH", "ingestion_runs", params={"id": f"eq.{run_id}"}, json_body={
                        "status": "partial" if inserted or skipped else "failed",
                        "completed_at": datetime.now(timezone.utc).isoformat(),
                        "records_inserted": inserted, "records_updated": 0, "records_skipped": skipped,
                        "error_summary": [{"stage": "passages_or_hadith_metadata", "type": type(exc).__name__}],
                    }, prefer="return=minimal")
                finally:
                    if isinstance(exc, SupabaseImportError):
                        raise
                    raise SupabaseImportError(f"Import failed ({type(exc).__name__}); run {run_id} recorded.") from None
            return {"work_id": work_id, "edition_id": edition_id, "ingestion_run_id": run_id,
                    "passages_seen": len(book.passages), "passages_inserted": inserted,
                    "passages_skipped": skipped, "hadith_metadata_inserted": meta_inserted,
                    "hadith_metadata_skipped": meta_skipped, "source_sha256": book.source_sha256,
                    "rights_status": "approved", "review_status": "pending", "publication_status": "draft",
                    "rag_release_status": "pending"}
        finally:
            _LOCK.release()
