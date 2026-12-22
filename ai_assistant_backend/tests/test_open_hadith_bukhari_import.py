from __future__ import annotations

import hashlib
import gzip
import io
import json
import zipfile

import pytest
import httpx

from app.knowledge.ingestion import open_hadith_bukhari as importer


def _row(record_id: str, *, number: int = 1, text: str = "نصٌّ أصلي", bab=None,
         isnad="سند", matn="متن", method="source", confidence="high", sub=None):
    numbers = {"printed": [number]}
    if sub is not None:
        numbers["sub"] = sub
    return {
        "id": record_id,
        "collection": "bukhari",
        "number": number,
        "numbers": numbers,
        "kitab": {"n": 1, "title": "كتاب الاختبار"},
        "bab": bab if bab is not None else {"n": 0, "title": None},
        "loc": [{"juz": 1, "page": 1}],
        "edition": {"shamela_id": 1681, "name": "السلطانية"},
        "refs": {"witness": number},
        "text": text,
        "text_plain": "نسخة بحثية مطبعة",
        "isnad": isnad,
        "matn": matn,
        "matn_method": method,
        "matn_confidence": confidence,
        "narrators": [],
        "corrected": False,
        "corrections": [],
    }


def _parse_rows(monkeypatch, rows):
    monkeypatch.setattr(importer, "EXPECTED_RECORDS", len(rows))
    raw = b"".join(json.dumps(row, ensure_ascii=False).encode("utf-8") + b"\n" for row in rows)
    return importer._parse_jsonl(raw)


def test_preserves_full_text_and_source_fields_with_duplicate_numbers_and_ids(monkeypatch):
    exact = " \u0627\u0654\u064e  ﷺ\u200f "
    records = _parse_rows(monkeypatch, [
        _row("bukhari:62", number=62, text=exact),
        _row("bukhari:62.2", number=62, text=exact, sub="م ١"),
    ])

    assert len(records) == 2
    assert records[0].text == exact
    assert records[0].content_sha256 == hashlib.sha256(exact.encode("utf-8")).hexdigest()
    assert records[0].passage_key != records[1].passage_key
    assert records[0].number == records[1].number == 62
    assert records[1].source_fields["numbers"]["sub"] == "م ١"
    assert records[0].source_fields["numbers"]["printed"] == [62]
    assert records[0].locator["source"]["record_id"] == "bukhari:62"
    assert records[0].locator["kitab"] == {"n": 1, "title": "كتاب الاختبار"}
    assert records[0].locator["bab"] == {"n": 0, "title": None}
    assert records[0].locator["loc"] == [{"juz": 1, "page": 1}]
    assert records[0].locator["refs"] == {"witness": 62}
    assert records[0].locator["isnad"] == "سند"
    assert records[0].locator["matn"] == "متن"
    assert records[0].locator["matn_method"] == "source"
    assert records[0].locator["matn_confidence"] == "high"
    assert records[0].locator["source_metadata"]["text_plain"] == "نسخة بحثية مطبعة"
    assert records[0].source_fields == {key: value for key, value in _row("bukhari:62", number=62).items()
                                        if key != "text"}


def test_pinned_release_archive_manifest_and_jsonl_hashes_are_verified(monkeypatch):
    row = _row("bukhari:1")
    jsonl = (json.dumps(row, ensure_ascii=False) + "\n").encode("utf-8")
    compressed = gzip.compress(jsonl, mtime=0)
    data_hash = hashlib.sha256(compressed).hexdigest()
    manifest = {
        "version": "0.1.0",
        "counts": {"bukhari": 1},
        "editions": {"bukhari": {"shamela_id": 1681}},
        "files": {"jsonl/bukhari.jsonl.gz": {"sha256": data_hash, "bytes": len(compressed)}},
    }
    manifest_raw = json.dumps(manifest).encode("utf-8")
    archive_io = io.BytesIO()
    with zipfile.ZipFile(archive_io, "w") as archive:
        archive.writestr("manifest.json", manifest_raw)
        archive.writestr("jsonl/bukhari.jsonl.gz", compressed)
    archive_bytes = archive_io.getvalue()
    monkeypatch.setattr(importer, "EXPECTED_RECORDS", 1)
    monkeypatch.setattr(importer, "EXPECTED_DATA_SHA256", data_hash)
    monkeypatch.setattr(importer, "EXPECTED_ARCHIVE_SHA256", hashlib.sha256(archive_bytes).hexdigest())

    parsed = importer.parse_release_bytes(archive_bytes)
    assert parsed.data_sha256 == data_hash
    assert parsed.manifest_sha256 == hashlib.sha256(manifest_raw).hexdigest()
    assert parsed.archive_sha256 == hashlib.sha256(archive_bytes).hexdigest()
    assert parsed.records[0].text == row["text"]

    monkeypatch.setattr(importer, "EXPECTED_ARCHIVE_SHA256", "0" * 64)
    with pytest.raises(importer.OpenHadithValidationError, match="archive SHA-256"):
        importer.parse_release_bytes(archive_bytes)


def test_postgrest_client_sets_server_headers_without_network_access():
    from app.knowledge.ingestion.supabase_rest import SupabaseKnowledgeRepository

    repository = SupabaseKnowledgeRepository(
        supabase_url="https://example.supabase.co", secret_key="test-only-key",
    )
    try:
        assert repository._client.headers["apikey"] == "test-only-key"
        assert "Authorization" not in repository._client.headers
        assert repository._client.headers["Accept-Profile"] == "knowledge"
        assert repository._client.headers["Content-Profile"] == "knowledge"
    finally:
        repository.close()


def test_postgrest_request_sends_json_and_prefer_and_parses_representation():
    from app.knowledge.ingestion.supabase_rest import SupabaseKnowledgeRepository

    class FakeResponse:
        status_code = 201
        is_error = False
        content = b"[{\"id\":\"work-1\"}]"

        def json(self):
            return [{"id": "work-1"}]

    class FakeClient:
        def __init__(self):
            self.request_args = None

        def request(self, *args, **kwargs):
            self.request_args = (args, kwargs)
            return FakeResponse()

        def close(self):
            pass

    client = FakeClient()
    repository = SupabaseKnowledgeRepository(
        supabase_url="https://example.supabase.co", secret_key="test-only-key", client=client,
    )
    result = repository._request(
        "POST", "source_works", json_body={"title": "test"}, prefer="return=representation",
    )
    args, kwargs = client.request_args
    assert args == ("POST", "https://example.supabase.co/rest/v1/source_works")
    assert kwargs["json"] == {"title": "test"}
    assert kwargs["headers"] == {"Prefer": "return=representation"}
    assert result == [{"id": "work-1"}]


def test_postgrest_timeout_is_sanitized_without_logging_secrets():
    from app.knowledge.ingestion.supabase_rest import SupabaseImportError, SupabaseKnowledgeRepository

    class TimeoutClient:
        def request(self, *args, **kwargs):
            raise httpx.ReadTimeout("test-only-key must not be printed")

        def close(self):
            pass

    repository = SupabaseKnowledgeRepository(
        supabase_url="https://example.supabase.co", secret_key="test-only-key", client=TimeoutClient(),
    )
    with pytest.raises(SupabaseImportError, match="ReadTimeout") as error:
        repository._request("GET", "source_works")
    assert "test-only-key" not in str(error.value)


def test_existing_passage_validation_pages_through_entire_edition():
    from app.knowledge.ingestion.open_hadith_repository import OpenHadithRepository

    records = tuple(
        importer.HadithRecord(
            f"bukhari:{number}", number, f"\u0646\u0635 {number}", _row(f"bukhari:{number}", number=number),
            f"open-hadith-data:v0.1.0:bukhari:{number}", hashlib.sha256(f"\u0646\u0635 {number}".encode()).hexdigest(),
        )
        for number in range(1, 1002)
    )
    source = importer.ParsedBukhari(records, "data", "manifest", "archive")
    rows = [{
        "passage_key": record.passage_key,
        "passage_type": "hadith",
        "language_code": "ar",
        "content_sha256": record.content_sha256,
        "original_text": record.text,
        "locator": record.locator,
    } for record in records]

    class PagedRepository(OpenHadithRepository):
        def __init__(self):
            self.offsets = []

        def _request(self, method, resource, *, params=None, json_body=None, prefer=None):
            self.offsets.append(params["offset"])
            start = int(params["offset"])
            return rows[start:start + int(params["limit"])]

    repository = PagedRepository()
    repository._validate_existing_passages("edition-1", source)
    assert repository.offsets == ["0", "1000"]


def test_source_split_is_distinguished_from_heuristic_and_missing_parts(monkeypatch):
    records = _parse_rows(monkeypatch, [
        _row("bukhari:1", method="source", confidence="high"),
        _row("bukhari:2", number=2, method="heuristic", confidence="high", isnad="سند تقريبي", matn=None),
        _row("bukhari:3", number=3, method="heuristic", confidence=None, isnad=None, matn=None),
    ])

    assert records[0].locator["split_trusted_from_source"] is True
    assert records[1].locator["split_trusted_from_source"] is False
    assert records[1].locator["isnad"] == "سند تقريبي"
    assert records[1].locator["matn"] is None
    assert records[2].text == "نصٌّ أصلي"
    summary = importer.summarize_source(importer.ParsedBukhari(records, "a", "b", "c"))
    assert summary["isnad_and_matn"] == 1
    assert summary["exactly_one_of_isnad_matn"] == 1
    assert summary["neither_isnad_nor_matn"] == 1
    assert summary["matn_methods"] == {"source": 1, "heuristic": 2}


def test_unassigned_bab_is_preserved_as_null_title(monkeypatch):
    records = _parse_rows(monkeypatch, [_row("bukhari:1", bab={"n": 0, "title": None})])
    assert records[0].locator["bab"] == {"n": 0, "title": None}


@pytest.mark.parametrize("mutate, message", [
    (lambda row: row.update(text="   "), "empty full text"),
    (lambda row: row.update(id="bukhari:1"), "Duplicate source id"),
    (lambda row: row.update(collection="muslim"), "Unexpected collection"),
    (lambda row: row.update(edition={"shamela_id": 735}), "does not identify"),
    (lambda row: row.update(bab={"n": 0, "title": "باب غير متوقع"}), "inconsistent unassigned bab"),
])
def test_rejects_malformed_source_rows(monkeypatch, mutate, message):
    first = _row("bukhari:1")
    second = _row("bukhari:2", number=2)
    mutate(second)
    with pytest.raises(importer.OpenHadithValidationError, match=message):
        _parse_rows(monkeypatch, [first, second])


def test_requires_unique_original_ids(monkeypatch):
    with pytest.raises(importer.OpenHadithValidationError, match="Duplicate source id"):
        _parse_rows(monkeypatch, [_row("bukhari:1"), _row("bukhari:1")])


def test_repository_rerun_uses_stable_source_ids_without_duplicate_passages():
    from app.knowledge.ingestion.open_hadith_repository import OpenHadithRepository

    records = (
        importer.HadithRecord("bukhari:62", 62, "نص مكرر", _row("bukhari:62"),
                              "open-hadith-data:v0.1.0:bukhari:62", "hash-a"),
        importer.HadithRecord("bukhari:62.2", 62, "نص مكرر", _row("bukhari:62.2", sub="م ١"),
                              "open-hadith-data:v0.1.0:bukhari:62.2", "hash-a"),
    )
    source = importer.ParsedBukhari(records, "data-hash", "manifest-hash", "archive-hash")

    class MemoryRepository(OpenHadithRepository):
        def __init__(self):
            self.passages = {}
            self.calls = []
            self.run_no = 0

        def _request(self, method, resource, *, params=None, json_body=None, prefer=None):
            self.calls.append((method, resource, params, json_body))
            if method == "GET" and resource == "source_works":
                return [{"id": "work-1", "original_title": "صحيح البخاري",
                         "author_display": "محمد بن إسماعيل البخاري", "language_code": "ar"}]
            if method == "GET" and resource == "source_editions":
                return [{"id": "edition-1", "content_checksum": "data-hash", "rights_status": "approved",
                         "review_status": "pending", "publication_status": "draft"}]
            if method == "GET" and resource == "ingestion_runs":
                return []
            if method == "GET" and resource == "source_passages":
                if params.get("passage_key", "").startswith("in."):
                    requested = set(params["passage_key"][4:-1].split(","))
                    return [self.passages[key] for key in requested if key in self.passages]
                    return [self.passages[key] for key in sorted(self.passages)]
            if method == "POST" and resource == "ingestion_runs":
                self.run_no += 1
                return [{"id": f"run-{self.run_no}"}]
            if method == "POST" and resource.startswith("source_passages?"):
                for row in json_body:
                    self.passages[row["passage_key"]] = {
                        "passage_key": row["passage_key"],
                        "passage_type": row["passage_type"],
                        "language_code": row["language_code"],
                        "content_sha256": row["content_sha256"],
                        "original_text": row["original_text"],
                        "locator": row["locator"],
                    }
                return json_body
            return []

    repository = MemoryRepository()
    first = repository.import_bukhari(source)
    second = repository.import_bukhari(source)

    assert first == {"seen": 2, "inserted": 2, "updated": 0, "skipped": 0}
    assert second == {"seen": 2, "inserted": 0, "updated": 0, "skipped": 2}
    assert len(repository.passages) == 2
    assert {row["passage_key"] for row in repository.passages.values()} == {
        "open-hadith-data:v0.1.0:bukhari:62", "open-hadith-data:v0.1.0:bukhari:62.2",
    }
    assert not any("hadith_metadata" in call[1] for call in repository.calls)
    assert all(call[0] not in {"DELETE", "PUT"} for call in repository.calls)


def test_new_edition_documents_oral_permission_and_keeps_review_draft():
    from app.knowledge.ingestion.open_hadith_repository import OpenHadithRepository

    record = importer.HadithRecord("bukhari:1", 1, "نص", _row("bukhari:1"),
                                   "open-hadith-data:v0.1.0:bukhari:1", "hash")
    source = importer.ParsedBukhari((record,), "data-hash", "manifest-hash", "archive-hash")

    class EditionRepository(OpenHadithRepository):
        def __init__(self):
            self.created_edition = None

        def _request(self, method, resource, *, params=None, json_body=None, prefer=None):
            if method == "GET" and resource == "source_editions":
                return []
            if method == "POST" and resource == "source_editions":
                self.created_edition = json_body
                return [{"id": "edition-1"}]
            if method == "GET" and resource == "source_passages":
                return []
            raise AssertionError((method, resource))

    repository = EditionRepository()
    assert repository._ensure_edition(source, "work-1") == "edition-1"
    assert repository.created_edition["rights_status"] == "approved"
    assert repository.created_edition["review_status"] == "pending"
    assert repository.created_edition["publication_status"] == "draft"
    assert "reported orally" in repository.created_edition["review_notes"]
    assert "No written license" in repository.created_edition["review_notes"]
    assert repository.created_edition["publisher"] is None
    assert repository.created_edition["edition_title"].endswith("Shamela source ID 1681)")
    assert repository.created_edition["source_uri"].endswith("/releases/tag/v0.1.0")
    assert repository.created_edition["rights_holder"] == (
        "samt-qa / open-hadith-data repository owners (permission reported orally)"
    )
    assert repository.created_edition["license_name"].startswith("Oral reuse permission reported")


def test_arabic_work_and_edition_metadata_are_valid_unicode():
    from app.knowledge.ingestion.open_hadith_repository import WORK_AUTHOR, WORK_TITLE

    assert WORK_TITLE == "\u0635\u062d\u064a\u062d \u0627\u0644\u0628\u062e\u0627\u0631\u064a"
    assert WORK_AUTHOR == "\u0645\u062d\u0645\u062f \u0628\u0646 \u0625\u0633\u0645\u0627\u0639\u064a\u0644 \u0627\u0644\u0628\u062e\u0627\u0631\u064a"
    record = importer.HadithRecord("bukhari:1", 1, "\u0646\u0635", _row("bukhari:1"),
                                   "open-hadith-data:v0.1.0:bukhari:1", "hash")
    assert record.locator["kitab"]["title"] == "\u0643\u062a\u0627\u0628 \u0627\u0644\u0627\u062e\u062a\u0628\u0627\u0631"
    assert "\ufffd" not in record.locator["kitab"]["title"]


@pytest.mark.parametrize("statuses", [
    {"rights_status": "restricted", "review_status": "pending", "publication_status": "draft"},
    {"rights_status": "denied", "review_status": "pending", "publication_status": "draft"},
    {"rights_status": "approved", "review_status": "rejected", "publication_status": "draft"},
    {"rights_status": "approved", "review_status": "pending", "publication_status": "published"},
    {"rights_status": "approved", "review_status": "pending", "publication_status": "archived"},
])
def test_existing_blocked_edition_states_abort_without_mutation(statuses):
    from app.knowledge.ingestion.open_hadith_repository import OpenHadithRepository
    from app.knowledge.ingestion.supabase_rest import SupabaseImportError

    record = importer.HadithRecord("bukhari:1", 1, "نص", _row("bukhari:1"),
                                   "open-hadith-data:v0.1.0:bukhari:1", "hash")
    source = importer.ParsedBukhari((record,), "data-hash", "manifest-hash", "archive-hash")

    class ExistingEdition(OpenHadithRepository):
        def __init__(self):
            self.writes = []

        def _request(self, method, resource, *, params=None, json_body=None, prefer=None):
            if method == "GET" and resource == "source_editions":
                return [{"id": "edition-1", "content_checksum": "data-hash", **statuses}]
            self.writes.append((method, resource))
            return []

    repository = ExistingEdition()
    with pytest.raises(SupabaseImportError):
        repository._ensure_edition(source, "work-1")
    assert repository.writes == []


def test_readonly_preflight_failure_happens_before_any_write():
    from app.knowledge.ingestion.open_hadith_repository import OpenHadithRepository
    from app.knowledge.ingestion.supabase_rest import SupabaseImportError

    record = importer.HadithRecord("bukhari:1", 1, "نص", _row("bukhari:1"),
                                   "open-hadith-data:v0.1.0:bukhari:1", "hash")
    source = importer.ParsedBukhari((record,), "data-hash", "manifest-hash", "archive-hash")

    class BrokenPreflight(OpenHadithRepository):
        def __init__(self):
            self.calls = []

        def _request(self, method, resource, *, params=None, json_body=None, prefer=None):
            self.calls.append((method, resource))
            if resource == "source_editions":
                raise SupabaseImportError("missing column")
            return []

    repository = BrokenPreflight()
    with pytest.raises(SupabaseImportError, match="preflight failed"):
        repository.import_bukhari(source)
    assert repository.calls
    assert all(method == "GET" for method, _ in repository.calls)


def test_preflight_checks_columns_used_by_writes_and_run_ordering():
    from app.knowledge.ingestion.open_hadith_repository import OpenHadithRepository, _PREFLIGHT_COLUMNS

    class ReadOnlyRepository(OpenHadithRepository):
        def __init__(self):
            self.requests = []

        def _request(self, method, resource, *, params=None, json_body=None, prefer=None):
            self.requests.append((method, resource, params))
            return []

    repository = ReadOnlyRepository()
    repository.preflight()
    assert {resource for _, resource, _ in repository.requests} == set(_PREFLIGHT_COLUMNS)
    assert all(method == "GET" for method, _, _ in repository.requests)
    assert all(params["limit"] == "0" for _, _, params in repository.requests)
    edition_columns = set(_PREFLIGHT_COLUMNS["source_editions"].split(","))
    assert {"edition_title", "publisher", "license_name", "license_uri", "rights_holder", "review_notes"} <= edition_columns
    assert "created_at" in _PREFLIGHT_COLUMNS["ingestion_runs"].split(",")


def test_import_refuses_a_concurrent_run_in_the_same_process():
    from app.knowledge.ingestion import open_hadith_repository as repository_module
    from app.knowledge.ingestion.open_hadith_repository import OpenHadithRepository
    from app.knowledge.ingestion.supabase_rest import SupabaseImportError

    record = importer.HadithRecord("bukhari:1", 1, "نص", _row("bukhari:1"),
                                   "open-hadith-data:v0.1.0:bukhari:1", "hash")
    source = importer.ParsedBukhari((record,), "data-hash", "manifest-hash", "archive-hash")

    class NoRequestRepository(OpenHadithRepository):
        def __init__(self):
            self.calls = []

        def _request(self, method, resource, *, params=None, json_body=None, prefer=None):
            self.calls.append((method, resource))
            return []

    repository = NoRequestRepository()
    assert repository_module._IMPORT_LOCK.acquire(blocking=False)
    try:
        with pytest.raises(SupabaseImportError, match="Another Bukhari import is running"):
            repository.import_bukhari(source)
    finally:
        repository_module._IMPORT_LOCK.release()
    assert repository.calls == []


@pytest.mark.parametrize("bad_fields", [
    {"content_sha256": "other-hash"},
    {"passage_type": "quran"},
    {"language_code": "en"},
    {"original_text": "مختلف"},
    {"locator": {"wrong": True}},
])
def test_existing_passage_mismatch_is_rejected_before_ingestion_run(bad_fields):
    from app.knowledge.ingestion.open_hadith_repository import OpenHadithRepository
    from app.knowledge.ingestion.supabase_rest import SupabaseImportError

    record = importer.HadithRecord("bukhari:1", 1, "النص الأصلي", _row("bukhari:1"),
                                   "open-hadith-data:v0.1.0:bukhari:1", "expected-hash")
    source = importer.ParsedBukhari((record,), "data-hash", "manifest-hash", "archive-hash")

    class ConflictRepository(OpenHadithRepository):
        def __init__(self):
            pass

        def _request(self, method, resource, *, params=None, json_body=None, prefer=None):
            if method == "GET" and params and params.get("limit") == "0":
                return []
            if method == "GET" and resource == "source_works":
                return [{"id": "work-1", "original_title": "صحيح البخاري",
                         "author_display": "محمد بن إسماعيل البخاري", "language_code": "ar"}]
            if method == "GET" and resource == "source_editions":
                return [{"id": "edition-1", "content_checksum": "data-hash", "rights_status": "approved",
                         "review_status": "pending", "publication_status": "draft"}]
            if method == "GET" and resource == "ingestion_runs":
                return []
            if method == "GET" and resource == "source_passages":
                row = {"passage_key": record.passage_key, "passage_type": "hadith", "language_code": "ar",
                       "content_sha256": record.content_sha256, "original_text": record.text,
                       "locator": record.locator}
                row.update(bad_fields)
                return [row]
            if method == "POST" and resource == "ingestion_runs":
                raise AssertionError("run must not start before conflict validation")
            raise AssertionError((method, resource))

    with pytest.raises(SupabaseImportError, match="differ from the pinned release"):
        ConflictRepository().import_bukhari(source)


@pytest.mark.parametrize("run_status", ["queued", "running"])
def test_existing_queued_or_running_run_blocks_new_run(run_status):
    from app.knowledge.ingestion.open_hadith_repository import OpenHadithRepository
    from app.knowledge.ingestion.supabase_rest import SupabaseImportError

    record = importer.HadithRecord("bukhari:1", 1, "النص", _row("bukhari:1"),
                                   "open-hadith-data:v0.1.0:bukhari:1", "hash")
    source = importer.ParsedBukhari((record,), "data-hash", "manifest-hash", "archive-hash")

    class UnresolvedRunRepository(OpenHadithRepository):
        def __init__(self):
            self.writes = []

        def _request(self, method, resource, *, params=None, json_body=None, prefer=None):
            if method == "GET" and params and params.get("limit") == "0":
                return []
            if method == "GET" and resource == "source_works":
                return [{"id": "work-1", "original_title": "صحيح البخاري",
                         "author_display": "محمد بن إسماعيل البخاري", "language_code": "ar"}]
            if method == "GET" and resource == "source_editions":
                return [{"id": "edition-1", "content_checksum": "data-hash", "rights_status": "approved",
                         "review_status": "pending", "publication_status": "draft"}]
            if method == "GET" and resource == "ingestion_runs":
                return [{"id": "run-old", "status": run_status}]
            self.writes.append((method, resource))
            raise AssertionError((method, resource))

    repository = UnresolvedRunRepository()
    with pytest.raises(SupabaseImportError, match="unresolved ingestion run"):
        repository.import_bukhari(source)
    assert repository.writes == []


def test_lost_response_after_committed_batch_is_recoverable_without_overwrite():
    from app.knowledge.ingestion.open_hadith_repository import OpenHadithRepository
    from app.knowledge.ingestion.supabase_rest import SupabaseImportError

    records = tuple(
        importer.HadithRecord(
            f"bukhari:{number}", number, f"\u0646\u0635 {number}", _row(f"bukhari:{number}", number=number),
            f"open-hadith-data:v0.1.0:bukhari:{number}", hashlib.sha256(f"\u0646\u0635 {number}".encode()).hexdigest(),
        )
        for number in range(1, 202)
    )
    source = importer.ParsedBukhari(records, "data-hash", "manifest-hash", "archive-hash")

    class CommitThenTimeout(OpenHadithRepository):
        def __init__(self):
            self.passages = {}
            self.runs = []
            self.lose_second_batch_response = True

        def _request(self, method, resource, *, params=None, json_body=None, prefer=None):
            if method == "GET" and params and params.get("limit") == "0":
                return []
            if method == "GET" and resource == "source_works":
                return [{"id": "work-1", "original_title": "صحيح البخاري",
                         "author_display": "محمد بن إسماعيل البخاري", "language_code": "ar"}]
            if method == "GET" and resource == "source_editions":
                return [{"id": "edition-1", "content_checksum": "data-hash", "rights_status": "approved",
                         "review_status": "pending", "publication_status": "draft"}]
            if method == "GET" and resource == "ingestion_runs":
                return [run for run in self.runs if run["status"] in {"queued", "running"}]
            if method == "GET" and resource == "source_passages":
                if params.get("passage_key", "").startswith("in."):
                    wanted = set(params["passage_key"][4:-1].split(","))
                    return [self.passages[key] for key in wanted if key in self.passages]
                return list(self.passages.values())
            if method == "POST" and resource == "ingestion_runs":
                run = {"id": f"run-{len(self.runs) + 1}", "status": "running"}
                self.runs.append(run)
                return [run]
            if method == "POST" and resource.startswith("source_passages?"):
                for row in json_body:
                    self.passages[row["passage_key"]] = {key: row[key] for key in
                        ("passage_key", "passage_type", "language_code", "content_sha256", "original_text", "locator")}
                if self.lose_second_batch_response and len(self.passages) > 200:
                    self.lose_second_batch_response = False
                    raise TimeoutError("simulated response loss after commit")
                return json_body
            if method == "PATCH" and resource == "ingestion_runs":
                run = next(item for item in self.runs if f"eq.{item['id']}" == params["id"])
                run.update(json_body)
                return []
            raise AssertionError((method, resource))

    repository = CommitThenTimeout()
    with pytest.raises(SupabaseImportError, match="marked for review"):
        repository.import_bukhari(source)
    assert len(repository.passages) == 201
    assert repository.runs[0]["status"] == "partial"

    resumed = repository.import_bukhari(source)
    assert resumed == {"seen": 201, "inserted": 0, "updated": 0, "skipped": 201}
    assert len(repository.passages) == 201
    assert repository.runs[1]["status"] == "succeeded"
