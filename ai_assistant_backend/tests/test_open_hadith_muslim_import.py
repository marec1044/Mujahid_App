from __future__ import annotations

import gzip
import hashlib
import json
from pathlib import Path
import unicodedata
import zipfile

import pytest

from app.knowledge.ingestion import open_hadith_muslim as importer
from app.knowledge.ingestion.open_hadith_muslim_repository import (
    EDITION_KEY,
    OpenHadithMuslimRepository,
    WORK_AUTHOR,
    WORK_TITLE,
)
from app.knowledge.ingestion.supabase_rest import SupabaseImportError


def _row(source_id: str, number: int | None, *, text: str | None = None) -> dict:
    return {
        "id": source_id,
        "collection": "muslim",
        "number": number,
        "numbers": {
            "printed": [number] if number is not None else [],
            "unnumbered": number is None,
            **({"sub": "test-subnumber"} if source_id.endswith(".2") else {}),
        },
        "kitab": {"n": 1, "title": "مقدمة"},
        "bab": {"n": 0, "title": None},
        "loc": [{"juz": 1, "page": 7}],
        "edition": {"shamela_id": 711, "name": "صحيح مسلم - ط التركية"},
        "refs": {"abd_al_baqi": 1, "shamela-1727": 1},
        "verse_refs": [],
        "corrected": False,
        "corrections": [],
        "isnad": None,
        "matn": None,
        "matn_method": "heuristic",
        "matn_confidence": None,
        "narrators": None,
        "text": text if text is not None else "نصٌّ أصليٌّ",
        "text_plain": "نص اصلي",
        "extra_source_field": {"keep": [1, 2]},
    }


def _parse_rows(monkeypatch, rows: list[dict]) -> tuple[importer.MuslimRecord, ...]:
    monkeypatch.setattr(importer, "EXPECTED_RECORDS", len(rows))
    raw = b"\n".join(json.dumps(row, ensure_ascii=False).encode("utf-8") for row in rows)
    return importer._parse_jsonl(raw)


def _source(rows: list[dict]) -> importer.ParsedMuslim:
    records = tuple(
        importer.MuslimRecord(
            source_id=row["id"],
            number=row["number"],
            text=row["text"],
            text_plain=row["text_plain"],
            source_record=row,
            raw_jsonl_line=json.dumps(row, ensure_ascii=False),
            passage_key=f"open-hadith-data:v0.1.0:{row['id']}",
            content_sha256=hashlib.sha256(row["text"].encode("utf-8")).hexdigest(),
        )
        for row in rows
    )
    return importer.ParsedMuslim(records, "data-hash", "manifest-hash", "archive-hash")


def test_muslim_rows_preserve_exact_text_original_ids_numbers_and_full_record(monkeypatch):
    rows = [
        _row("muslim:5", 5, text="ا\u0654"),
        _row("muslim:5.2", 5, text="ا\u0654"),
        _row("muslim:u8", None, text="مقدمة بلا رقم"),
    ]
    records = _parse_rows(monkeypatch, rows)

    assert [record.source_id for record in records] == ["muslim:5", "muslim:5.2", "muslim:u8"]
    assert records[0].text == rows[0]["text"]
    assert records[0].text.encode("utf-8") == rows[0]["text"].encode("utf-8")
    assert unicodedata.normalize("NFC", records[0].text) != records[0].text
    assert records[0].raw_jsonl_line.encode("utf-8") == json.dumps(
        rows[0], ensure_ascii=False
    ).encode("utf-8")
    assert records[0].content_sha256 == hashlib.sha256(rows[0]["text"].encode("utf-8")).hexdigest()
    assert records[0].text_plain == rows[0]["text_plain"]
    assert records[0].locator["record"] == rows[0]
    assert records[0].locator["text_plain"] == rows[0]["text_plain"]
    assert json.loads(records[0].raw_jsonl_line) == rows[0]
    assert records[1].locator["record"]["numbers"]["sub"] == "test-subnumber"
    assert records[2].number is None
    assert records[2].locator["record"]["numbers"]["unnumbered"] is True
    assert len({record.passage_key for record in records}) == len(records)
    assert all(record.passage_key.endswith(record.source_id) for record in records)


def test_row_summary_keeps_repeated_numbers_and_exact_duplicate_texts(monkeypatch):
    rows = [
        _row("muslim:5", 5, text="نص مكرر"),
        _row("muslim:5.2", 5, text="نص مكرر"),
        _row("muslim:u8", None, text="نص المقدمة"),
    ]
    records = _parse_rows(monkeypatch, rows)
    source = importer.ParsedMuslim(records, "data", "manifest", "archive")
    summary = importer.summarize_source(source)

    assert summary["records"] == summary["unique_ids"] == 3
    assert summary["duplicate_number_groups_within_book"] == 1
    assert summary["unnumbered"] == 1
    assert summary["exact_duplicate_text_groups"] == 1
    assert summary["records_in_exact_duplicate_text_groups"] == 2


def test_rejects_invalid_utf8_json_blank_duplicate_and_wrong_edition(monkeypatch):
    monkeypatch.setattr(importer, "EXPECTED_RECORDS", 1)
    with pytest.raises(importer.OpenHadithMuslimValidationError, match="Invalid UTF-8 JSON"):
        importer._parse_jsonl(b"\xff")
    with pytest.raises(importer.OpenHadithMuslimValidationError, match="Invalid UTF-8 JSON"):
        importer._parse_jsonl(b"{")
    with pytest.raises(importer.OpenHadithMuslimValidationError, match="Blank JSONL line"):
        importer._parse_jsonl(b"\n")

    row = _row("muslim:1", 1)
    with pytest.raises(importer.OpenHadithMuslimValidationError, match="Duplicate source id"):
        importer._parse_jsonl(b"\n".join(json.dumps(row).encode() for _ in range(2)))

    row["edition"]["shamela_id"] = 1727
    with pytest.raises(importer.OpenHadithMuslimValidationError, match="base Shamela 711"):
        _parse_rows(monkeypatch, [row])


@pytest.mark.parametrize(
    ("mutate", "message"),
    [
        (lambda row: row.update(id="bukhari:1"), "Invalid original Muslim id"),
        (lambda row: row.update(number=0), "Invalid nullable primary number"),
        (lambda row: row.update(text="  "), "Missing or empty full text"),
        (lambda row: row.update(text_plain=""), "Missing or empty text_plain"),
        (lambda row: row.update(bab={"n": 0, "title": "باب"}), "inconsistent unassigned bab"),
        (lambda row: row.update(numbers={"printed": ["1"]}), "invalid numbers.printed"),
        (lambda row: row.update(kitab=None), "no object field kitab"),
    ],
)
def test_rejects_invalid_source_rows(monkeypatch, mutate, message):
    row = _row("muslim:1", 1)
    mutate(row)
    with pytest.raises(importer.OpenHadithMuslimValidationError, match=message):
        _parse_rows(monkeypatch, [row])


def test_release_archive_manifest_data_and_archive_hashes_are_checked(monkeypatch):
    row = _row("muslim:1", 1)
    data = gzip.compress(json.dumps(row, ensure_ascii=False).encode("utf-8") + b"\n")
    manifest = {
        "version": "0.1.0",
        "counts": {"muslim": 1},
        "editions": {"muslim": {"shamela_id": 711}},
        "files": {"jsonl/muslim.jsonl.gz": {"sha256": hashlib.sha256(data).hexdigest(), "bytes": len(data)}},
    }
    manifest_bytes = json.dumps(manifest, separators=(",", ":")).encode("utf-8")
    import io

    archive_stream = io.BytesIO()
    with zipfile.ZipFile(archive_stream, "w", zipfile.ZIP_DEFLATED) as bundle:
        bundle.writestr("release/manifest.json", manifest_bytes)
        bundle.writestr("release/jsonl/muslim.jsonl.gz", data)
    archive = archive_stream.getvalue()
    monkeypatch.setattr(importer, "EXPECTED_RECORDS", 1)
    monkeypatch.setattr(importer, "EXPECTED_ARCHIVE_SHA256", hashlib.sha256(archive).hexdigest())
    monkeypatch.setattr(importer, "EXPECTED_DATA_SHA256", hashlib.sha256(data).hexdigest())
    monkeypatch.setattr(importer, "EXPECTED_MANIFEST_SHA256", hashlib.sha256(manifest_bytes).hexdigest())

    parsed = importer.parse_release_bytes(archive)
    assert len(parsed.records) == 1
    assert parsed.archive_sha256 == hashlib.sha256(archive).hexdigest()
    assert parsed.manifest_sha256 == hashlib.sha256(manifest_bytes).hexdigest()
    assert parsed.data_sha256 == hashlib.sha256(data).hexdigest()

    with monkeypatch.context() as patcher:
        patcher.setattr(importer, "EXPECTED_DATA_SHA256", "0" * 64)
        with pytest.raises(importer.OpenHadithMuslimValidationError, match="Compressed Muslim JSONL hash"):
            importer.parse_release_bytes(archive)
    with monkeypatch.context() as patcher:
        patcher.setattr(importer, "EXPECTED_MANIFEST_SHA256", "0" * 64)
        with pytest.raises(importer.OpenHadithMuslimValidationError, match="Manifest SHA-256"):
            importer.parse_release_bytes(archive)
    with pytest.raises(importer.OpenHadithMuslimValidationError, match="archive SHA-256"):
        importer.parse_release_bytes(archive + b"tamper")


class MemoryRepository(OpenHadithMuslimRepository):
    def __init__(self):
        self.works: list[dict] = []
        self.editions: list[dict] = []
        self.passages: dict[str, dict] = {}
        self.runs: list[dict] = []
        self.calls: list[tuple[str, str, dict | None]] = []
        self.fail_after_passage_commit = False
        self.failed_once = False
        self.fail_succeeded_run_update = False

    def _request(self, method, resource, *, params=None, json_body=None, prefer=None):
        table = resource.split("?", 1)[0]
        self.calls.append((method, table, params))
        if method == "GET" and table in {"source_works", "source_editions"} and params.get("limit") == "0":
            return []
        if method == "GET" and table == "source_works":
            return [row for row in self.works if row["title"] == params["title"][3:]]
        if method == "POST" and table == "source_works":
            row = {**json_body, "id": "work-1"}
            self.works.append(row)
            return [row]
        if method == "GET" and table == "source_editions":
            return [row for row in self.editions if row["source_work_id"] == params["source_work_id"][3:]
                    and row["edition_key"] == params["edition_key"][3:]]
        if method == "POST" and table == "source_editions":
            row = {**json_body, "id": "edition-1"}
            self.editions.append(row)
            return [row]
        if method == "GET" and table == "ingestion_runs":
            if "status" in params:
                return [row for row in self.runs if row["status"] in {"queued", "running"}]
            return self.runs
        if method == "POST" and table == "ingestion_runs":
            row = {**json_body, "id": f"run-{len(self.runs) + 1}"}
            self.runs.append(row)
            return [row]
        if method == "GET" and table == "source_passages":
            offset = int(params.get("offset", "0"))
            limit = int(params.get("limit", "1000"))
            rows = list(self.passages.values())
            return rows[offset:offset + limit]
        if method == "POST" and table == "source_passages":
            saved = []
            for row in json_body:
                self.passages[row["passage_key"]] = row
                saved.append(row)
            if self.fail_after_passage_commit and not self.failed_once:
                self.failed_once = True
                raise SupabaseImportError("simulated connection loss after commit")
            return saved
        if method == "PATCH" and table == "ingestion_runs":
            run = next(item for item in self.runs if item["id"] == params["id"][3:])
            if json_body.get("status") == "succeeded" and self.fail_succeeded_run_update:
                raise SupabaseImportError("simulated run completion connection loss")
            run.update(json_body)
            return []
        raise AssertionError((method, resource, params))


def test_repository_rerun_is_idempotent_and_keeps_exact_original_text():
    rows = [_row("muslim:5", 5), _row("muslim:5.2", 5), _row("muslim:u8", None)]
    source = _source(rows)
    repository = MemoryRepository()

    first = repository.import_muslim(source)
    second = repository.import_muslim(source)

    assert first == {"seen": 3, "inserted": 3, "updated": 0, "skipped": 0}
    assert second == {"seen": 3, "inserted": 0, "updated": 0, "skipped": 3}
    assert len(repository.passages) == 3
    saved = repository.passages[source.records[0].passage_key]
    assert saved["original_text"] == rows[0]["text"]
    assert saved["locator"]["record"] == rows[0]
    assert saved["passage_type"] == "hadith"
    assert not any(table == "hadith_metadata" for _, table, _ in repository.calls)
    assert all(method not in {"DELETE", "PUT"} for method, _, _ in repository.calls)
    assert repository.works[0]["title"] == WORK_TITLE
    assert repository.works[0]["author_display"] == WORK_AUTHOR
    assert repository.editions[0]["edition_key"] == EDITION_KEY
    assert repository.editions[0]["rights_status"] == "approved"
    assert repository.editions[0]["review_status"] == "pending"
    assert repository.editions[0]["publication_status"] == "draft"
    assert "reported by Mujahid team lead" in repository.editions[0]["license_name"]
    assert "no written license" in repository.editions[0]["license_name"]
    assert "unresolved" in repository.editions[0]["review_notes"]
    assert "Shamela ID 1727" in repository.editions[0]["review_notes"]
    assert "rights holder for the digitized Shamela 711 text is not identified" in repository.editions[0]["rights_holder"]


def test_existing_passage_conflict_stops_without_overwriting():
    source = _source([_row("muslim:1", 1)])
    repository = MemoryRepository()
    repository.import_muslim(source)
    key = source.records[0].passage_key
    repository.passages[key]["original_text"] = "manual conflict"
    before = len(repository.runs)

    with pytest.raises(SupabaseImportError, match="differ from pinned"):
        repository.import_muslim(source)

    assert repository.passages[key]["original_text"] == "manual conflict"
    assert len(repository.runs) == before + 1
    assert repository.runs[-1]["status"] == "failed"


def test_existing_edition_metadata_conflict_stops_before_new_run():
    repository = MemoryRepository()
    source = _source([_row("muslim:1", 1)])
    repository.import_muslim(source)
    repository.editions[0]["source_uri"] = "https://example.invalid/wrong-source"
    before = len(repository.runs)

    with pytest.raises(SupabaseImportError, match="edition metadata differs"):
        repository.import_muslim(source)

    assert repository.editions[0]["source_uri"] == "https://example.invalid/wrong-source"
    assert len(repository.runs) == before


def test_stale_passage_is_not_deleted_and_run_is_marked_failed():
    repository = MemoryRepository()
    source = _source([_row("muslim:1", 1)])
    repository.import_muslim(source)
    stale_key = "legacy-muslim-row"
    repository.passages[stale_key] = {
        "passage_key": stale_key,
        "passage_type": "hadith",
        "language_code": "ar",
        "content_sha256": "0" * 64,
        "original_text": "legacy",
        "locator": {},
    }

    with pytest.raises(SupabaseImportError, match="absent from pinned"):
        repository.import_muslim(source)

    assert stale_key in repository.passages
    assert repository.runs[-1]["status"] == "failed"


def test_unresolved_run_blocks_a_second_import_before_any_new_write():
    repository = MemoryRepository()
    source = _source([_row("muslim:1", 1)])
    repository.import_muslim(source)
    repository.runs[-1]["status"] = "running"
    before_calls = len(repository.calls)
    before_works = len(repository.works)
    before_editions = len(repository.editions)
    before_passages = len(repository.passages)

    with pytest.raises(SupabaseImportError, match="unresolved ingestion run"):
        repository.import_muslim(source)

    later_calls = repository.calls[before_calls:]
    assert all(method == "GET" for method, _, _ in later_calls)
    assert len(repository.works) == before_works
    assert len(repository.editions) == before_editions
    assert len(repository.passages) == before_passages


def test_failure_to_mark_success_is_reported_with_run_recovery_instructions():
    repository = MemoryRepository()
    repository.fail_succeeded_run_update = True
    source = _source([_row("muslim:1", 1)])

    with pytest.raises(SupabaseImportError, match="could not be marked succeeded"):
        repository.import_muslim(source)

    assert len(repository.passages) == 1
    assert repository.runs[0]["status"] == "running"


def test_connection_failure_during_preflight_causes_no_writes():
    class OfflineRepository(MemoryRepository):
        def _request(self, method, resource, *, params=None, json_body=None, prefer=None):
            self.calls.append((method, resource, params))
            if method == "GET":
                raise SupabaseImportError("simulated unavailable service")
            raise AssertionError("A write was attempted after failed read-only preflight")

    repository = OfflineRepository()
    with pytest.raises(SupabaseImportError, match="preflight failed"):
        repository.import_muslim(_source([_row("muslim:1", 1)]))
    assert repository.works == []
    assert repository.editions == []
    assert repository.passages == {}
    assert repository.runs == []


def test_committed_batch_timeout_is_marked_partial_and_retry_is_safe():
    repository = MemoryRepository()
    repository.fail_after_passage_commit = True
    source = _source([_row("muslim:1", 1), _row("muslim:u8", None)])

    with pytest.raises(SupabaseImportError, match="connection loss"):
        repository.import_muslim(source)
    assert len(repository.passages) == 2
    assert repository.runs[0]["status"] == "partial"

    resumed = repository.import_muslim(source)
    assert resumed == {"seen": 2, "inserted": 0, "updated": 0, "skipped": 2}
    assert len(repository.passages) == 2
    assert repository.runs[1]["status"] == "succeeded"


def test_default_cli_path_is_dry_run_and_never_creates_repository(monkeypatch, capsys):
    from app.scripts import import_open_hadith_muslim as script

    source = _source([_row("muslim:1", 1)])
    monkeypatch.setattr(script, "load_release_archive", lambda path: source)

    assert script.main(["--archive", str(Path("archive.zip"))]) == 0
    output = capsys.readouterr().out
    assert "Dry run passed" in output
    assert "Database was not contacted" in output
