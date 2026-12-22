from __future__ import annotations

import hashlib
import json
from pathlib import Path
import tempfile

import pytest

from app.knowledge.ingestion import jaguar_hisn_muslim as importer
from app.knowledge.ingestion.jaguar_hisn_repository import (
    EDITION_KEY,
    PASSAGE_TYPE,
    JaguarHisnRepository,
    WORK_AUTHOR,
    WORK_TITLE,
)
from app.knowledge.ingestion.supabase_rest import SupabaseImportError


def _document(rows: list[dict], *, chapters: list[dict] | None = None) -> dict:
    chapters = chapters or [
        {"chapter_number": 1, "name_ar": "باب أول", "name_en": "chapter one"},
        {"chapter_number": 2, "name_ar": "باب ثان", "name_en": "chapter two"},
    ]
    return {
        "collection": {
            "id": "hisn", "name_ar": "حصن المسلم", "author_ar": "سعيد القحطاني",
            "scraped_at": "2026-02-07T14:51:02.447Z", "name_en": "English collection",
        },
        "chapters": chapters,
        "duas": rows,
        "stats": {"total_chapters": len(chapters), "total_duas": len(rows)},
    }


def _row(source_id: str, chapter_number: int, *, text: str = "نصٌّ أصليّ") -> dict:
    return {
        "chapter_number": chapter_number,
        "context_en": "do not import this gloss",
        "context_transliteration": "do not import this transliteration",
        "dua_number": source_id,
        "hisn_reference": None,
        "reference": f"Hisn al-Muslim {source_id}",
        "text_ar": text,
        "translation": "do not import this translation",
        "transliteration": "do not import this transliteration",
        "url_source": f"https://sunnah.com/hisn:{source_id}",
    }


def _parse(document: dict):
    raw = json.dumps(document, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    return importer.parse_data_bytes(
        raw,
        expected_sha256=hashlib.sha256(raw).hexdigest(),
        expected_bytes=len(raw),
        expected_chapters=len(document["chapters"]),
        expected_duas=len(document["duas"]),
    )


def test_pinned_release_archive_when_local_audit_file_is_available():
    archive = Path(tempfile.gettempdir()) / "mujahid_hisn_audit_v110" / "collections-json.zip"
    if not archive.exists():
        pytest.skip("Local audited v1.1.0 archive is not present in this environment.")
    source = importer.load_archive(archive)
    summary = importer.summarize(source)
    assert summary["chapters"] == 132
    assert summary["duas"] == 268
    assert summary["unique_source_ids"] == 268
    assert summary["exact_duplicate_text_groups"] == 1
    assert summary["duplicate_text_ids"] == [["9", "12"]]
    assert next(dua for dua in source.duas if dua.source_id == "75a").passage_key.endswith(":75a")
    assert source.archive_sha256 == importer.EXPECTED_ARCHIVE_SHA256
    assert source.data_sha256 == importer.EXPECTED_DATA_SHA256


def test_source_text_is_verbatim_and_source_fields_are_kept_without_translation_fields():
    original = "أذكارٌ بِسْمِ اللهِ — نصّ"
    source = _parse(_document([_row("75a", 1, text=original)]))
    dua = source.duas[0]
    assert dua.text == original
    assert dua.content_sha256 == hashlib.sha256(original.encode("utf-8")).hexdigest()
    assert dua.source_id == "75a"
    assert dua.passage_key == "jaguar16:hisn:v1.1.0:75a"
    assert dua.locator["source_record"]["text_ar"] == original
    assert not set(importer.EXCLUDED_TRANSLATION_FIELDS).intersection(dua.locator["source_record"])
    assert dua.locator["excluded_source_fields"] == list(importer.EXCLUDED_TRANSLATION_FIELDS)


def test_exact_duplicate_text_is_preserved_as_two_distinct_passages():
    source = _parse(_document([_row("9", 1), _row("12", 2)]))
    assert len(source.duas) == 2
    assert source.duas[0].text == source.duas[1].text
    assert source.duas[0].passage_key != source.duas[1].passage_key
    assert importer.summarize(source)["exact_duplicate_text_groups"] == 1


@pytest.mark.parametrize("mutate", [
    lambda rows: rows[0].update(text_ar="  \t"),
    lambda rows: rows[0].update(reference=""),
    lambda rows: rows[0].update(url_source=""),
    lambda rows: rows.append(dict(rows[0])),
])
def test_empty_required_fields_duplicate_ids_and_bad_urls_are_rejected(mutate):
    rows = [_row("1", 1)]
    mutate(rows)
    with pytest.raises(importer.HisnValidationError):
        _parse(_document(rows))


def test_missing_hisn_reference_is_allowed_and_reported():
    source = _parse(_document([_row("149", 1)]))
    assert source.duas[0].hisn_reference is None
    assert importer.summarize(source)["missing_hisn_reference"] == 1


def test_chapter_link_must_exist_and_chapters_must_be_unique_and_complete():
    with pytest.raises(importer.HisnValidationError, match="unknown chapter"):
        _parse(_document([_row("1", 3)]))
    chapters = [
        {"chapter_number": 1, "name_ar": "باب أول"},
        {"chapter_number": 1, "name_ar": "باب مكرر"},
    ]
    with pytest.raises(importer.HisnValidationError, match="duplicate"):
        _parse(_document([_row("1", 1)], chapters=chapters))


def test_invalid_utf8_and_hash_mismatch_are_rejected():
    with pytest.raises(importer.HisnValidationError, match="byte length or SHA-256"):
        importer.parse_data_bytes(b"{}")
    with pytest.raises(importer.HisnValidationError, match="UTF-8 JSON"):
        importer.parse_data_bytes(
            b"\xff", expected_sha256=hashlib.sha256(b"\xff").hexdigest(),
            expected_bytes=1, expected_chapters=0, expected_duas=0,
        )


class MemoryRepository(JaguarHisnRepository):
    def __init__(self):
        self.work = None
        self.edition = None
        self.passages: dict[str, dict] = {}
        self.runs: dict[str, dict] = {}
        self.next_id = 1
        self.passage_post_calls = 0

    def _id(self):
        value = str(self.next_id)
        self.next_id += 1
        return value

    def _request(self, method, resource, *, params=None, json_body=None, prefer=None):
        table = resource.split("?", 1)[0]
        if method == "GET" and params and params.get("limit") == "0":
            return []
        if method == "GET" and table == "source_works":
            return [self.work] if self.work else []
        if method == "POST" and table == "source_works":
            self.work = {"id": self._id(), **json_body}
            return [self.work]
        if method == "GET" and table == "source_editions":
            return [self.edition] if self.edition else []
        if method == "POST" and table == "source_editions":
            self.edition = {"id": self._id(), **json_body}
            return [self.edition]
        if method == "GET" and table == "ingestion_runs":
            if params and params.get("status") == "in.(queued,running)":
                return [run for run in self.runs.values() if run["status"] in ("queued", "running")]
            return []
        if method == "POST" and table == "ingestion_runs":
            run_id = self._id()
            self.runs[run_id] = {"id": run_id, **json_body}
            return [self.runs[run_id]]
        if method == "GET" and table == "source_passages":
            return list(self.passages.values())
        if method == "POST" and table == "source_passages":
            self.passage_post_calls += 1
            saved = []
            for row in json_body:
                value = {"id": self._id(), **row}
                self.passages[row["passage_key"]] = value
                saved.append(value)
            return saved
        if method == "PATCH" and table == "ingestion_runs":
            run_id = params["id"].removeprefix("eq.")
            self.runs[run_id].update(json_body)
            return []
        raise AssertionError(f"Unexpected mocked request {method} {resource}")


def test_repository_rerun_is_idempotent_and_does_not_update_rows():
    source = _parse(_document([_row("1", 1), _row("2", 2)]))
    repo = MemoryRepository()
    first = repo.import_hisn(source)
    before = {key: dict(value) for key, value in repo.passages.items()}
    second = repo.import_hisn(source)
    assert first == {"seen": 2, "inserted": 2, "updated": 0, "skipped": 0}
    assert second == {"seen": 2, "inserted": 0, "updated": 0, "skipped": 2}
    assert repo.passages == before
    assert repo.passage_post_calls == 1
    assert all(row["passage_type"] == PASSAGE_TYPE for row in repo.passages.values())
    assert repo.work["title"] == WORK_TITLE and repo.work["author_display"] == WORK_AUTHOR
    assert repo.edition["edition_key"] == EDITION_KEY
    assert repo.edition["rights_status"] == "pending"
    assert repo.edition["review_status"] == "pending"
    assert repo.edition["publication_status"] == "draft"


def test_repository_rejects_conflicting_existing_passage_without_overwrite():
    source = _parse(_document([_row("1", 1)]))
    repo = MemoryRepository()
    repo.import_hisn(source)
    key = source.duas[0].passage_key
    before = dict(repo.passages[key])
    repo.passages[key]["original_text"] = "محتوى مختلف"
    changed = dict(repo.passages[key])
    with pytest.raises(SupabaseImportError, match="differ"):
        repo.import_hisn(source)
    assert repo.passages[key] == changed
    assert repo.passages[key] != before


def test_repository_refuses_to_start_when_prior_run_is_unresolved():
    source = _parse(_document([_row("1", 1)]))
    repo = MemoryRepository()
    repo.work = {"id": "w", "title": WORK_TITLE, "original_title": WORK_TITLE,
                 "author_display": WORK_AUTHOR, "language_code": "ar", "work_type": "dua_collection"}
    repo.edition = {"id": "e", **repo._edition_payload(source, "w")}
    repo.runs["stuck"] = {"id": "stuck", "status": "running"}
    with pytest.raises(SupabaseImportError, match="unresolved ingestion run"):
        repo.import_hisn(source)
    assert not repo.passages
