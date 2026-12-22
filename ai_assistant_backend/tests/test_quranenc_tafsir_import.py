from __future__ import annotations

import hashlib
from typing import Any

import httpx
import pytest

from app.knowledge.ingestion.quranenc_tafsir import (
    QuranEncClient, QuranEncValidationError, TafsirPassage, TafsirSource, load_moyassar, load_saadi,
)


class FakeClient:
    def __init__(self, routes: dict[str, Any]):
        self.routes = routes
        self.urls: list[str] = []

    def get(self, url: str):
        self.urls.append(url)
        path = url.split("/api/v1/", 1)[1]
        if path not in self.routes:
            raise AssertionError(f"unexpected QuranEnc API path {path}")
        return httpx.Response(200, json=self.routes[path], request=httpx.Request("GET", url))

    def close(self):
        pass


def _moyassar_routes(*, duplicate: bool = False, empty: bool = False):
    routes: dict[str, Any] = {"translations/updates?key=arabic_moyassar":
        {"key": "arabic_moyassar", "version": "1.0.1", "last_update": 12345}}
    next_id = 1
    for surah, count in __import__("app.knowledge.ingestion.tanzil_quran", fromlist=["DEFAULT_EXPECTED_COUNTS"]).DEFAULT_EXPECTED_COUNTS.items():
        records = []
        for aya in range(1, count + 1):
            records.append({"id": str(next_id), "sura": str(surah), "aya": str(aya),
                            "translation": "تفسيرٌ كما ورد" if not empty or next_id != 1 else ""})
            next_id += 1
        if duplicate and surah == 1:
            records[1] = dict(records[0])
        routes[f"translation/sura/arabic_moyassar/{surah}"] = records
    return routes


def _saadi_routes():
    from app.knowledge.ingestion.tanzil_quran import DEFAULT_EXPECTED_COUNTS
    routes: dict[str, Any] = {"tafsirs/list/ar?localization=ar": [
        {"key": "arabic_saadi", "version": "V1.0.0"}]}
    block_id = 1
    for surah, count in DEFAULT_EXPECTED_COUNTS.items():
        blocks = []
        if surah == 1:
            header = {"id": "dup", "sura": "1", "from_aya": "0", "to_aya": "0",
                      "type": "header", "text": "عنوان السورة"}
            blocks.extend([header, dict(header)])
            blocks.extend([
                {"id": "dup", "sura": "1", "from_aya": "1", "to_aya": "3", "type": "tafsir", "text": "نص المقطع الأول"},
                {"id": "overlap", "sura": "1", "from_aya": "2", "to_aya": "7", "type": "tafsir", "text": "مقطع متداخل محفوظ"},
            ])
        else:
            blocks.append({"id": str(block_id), "sura": str(surah), "from_aya": "1", "to_aya": str(count),
                           "type": "tafsir", "text": f"تفسير {surah}"})
        block_id += 1
        routes[f"tafsir/sura/arabic_saadi/{surah}"] = blocks
    return routes


def test_moyassar_validates_full_coverage_unique_coordinates_and_exact_text():
    fake = FakeClient(_moyassar_routes())
    source = load_moyassar(QuranEncClient(fake))
    assert source.key == "arabic_moyassar" and source.version == "V1.0.1"
    assert len(source.passages) == 6236
    assert len({p.passage_key for p in source.passages}) == 6236
    assert source.passages[0].text == "تفسيرٌ كما ورد"
    assert source.passages[0].content_sha256 == hashlib.sha256("تفسيرٌ كما ورد".encode()).hexdigest()
    assert len(source.raw_sha256) == 115


def test_moyassar_text_is_not_unicode_normalized_or_trimmed():
    routes = _moyassar_routes()
    original = "  \u0627\u0654\u064e  "
    routes["translation/sura/arabic_moyassar/1"][0]["translation"] = original
    source = load_moyassar(QuranEncClient(FakeClient(routes)))
    assert source.passages[0].text == original
    assert source.passages[0].content_sha256 == hashlib.sha256(original.encode("utf-8")).hexdigest()
    assert original != "  \u0622\u064e  "


def test_moyassar_rejects_empty_duplicate_and_wrong_version():
    with pytest.raises(QuranEncValidationError, match="empty"):
        load_moyassar(QuranEncClient(FakeClient(_moyassar_routes(empty=True))))
    with pytest.raises(QuranEncValidationError, match="Expected arabic_moyassar V1.0.1"):
        routes = _moyassar_routes()
        routes["translations/updates?key=arabic_moyassar"]["version"] = "1.0.0"
        load_moyassar(QuranEncClient(FakeClient(routes)))
    with pytest.raises(QuranEncValidationError):
        load_moyassar(QuranEncClient(FakeClient(_moyassar_routes(duplicate=True))))


def test_saadi_preserves_original_blocks_zero_ranges_overlaps_and_duplicate_ids():
    source = load_saadi(QuranEncClient(FakeClient(_saadi_routes())))
    assert source.key == "arabic_saadi" and source.version == "V1.0.0"
    assert len(source.passages) == 117
    first, exact_duplicate, repeated, overlap = source.passages[:4]
    assert (first.locator["from_aya"], first.locator["to_aya"]) == (0, 0)
    assert first.locator["quranenc_block"] == {
        "id": "dup", "sura": "1", "from_aya": "0", "to_aya": "0", "type": "header", "text": "عنوان السورة"}
    assert repeated.locator["quranenc_block"]["id"] == "dup"
    assert exact_duplicate.locator["quranenc_block"] == first.locator["quranenc_block"]
    assert exact_duplicate.passage_key != first.passage_key
    assert overlap.locator["quranenc_block"]["from_aya"] == "2"
    assert repeated.passage_key != first.passage_key
    assert overlap.text == "مقطع متداخل محفوظ"


def test_saadi_rejects_gaps_and_empty_text():
    routes = _saadi_routes()
    routes["tafsir/sura/arabic_saadi/2"][0]["from_aya"] = "2"
    with pytest.raises(QuranEncValidationError, match="coverage has gaps"):
        load_saadi(QuranEncClient(FakeClient(routes)))
    routes = _saadi_routes()
    routes["tafsir/sura/arabic_saadi/1"][0]["text"] = "  "
    with pytest.raises(QuranEncValidationError, match="empty"):
        load_saadi(QuranEncClient(FakeClient(routes)))
    routes = _saadi_routes()
    routes["tafsir/sura/arabic_saadi/1"][0]["id"] = None
    with pytest.raises(QuranEncValidationError, match="original id"):
        load_saadi(QuranEncClient(FakeClient(routes)))


def test_repository_writes_tafsir_passages_without_quran_metadata():
    from app.knowledge.ingestion.quranenc_repository import QuranEncRepository

    class RestFake:
        def __init__(self):
            self.calls = []

        def request(self, method, url, *, params=None, json=None, headers=None):
            resource = url.split("/rest/v1/", 1)[1]
            self.calls.append((method, resource, json))
            if resource == "source_works" and method == "GET":
                result = []
            elif resource == "source_works" and method == "POST":
                result = [{"id": "work-1", "original_title": json["original_title"],
                           "author_display": json["author_display"], "language_code": "ar"}]
            elif resource == "source_editions":
                result = [{"id": "edition-1", "content_checksum": "sha", "rights_status": "pending",
                           "review_status": "pending", "publication_status": "draft"}]
            elif resource == "ingestion_runs":
                result = [{"id": "run-1"}] if method == "POST" else []
            elif resource == "source_passages":
                result = []
            elif resource.startswith("source_passages?"):
                result = [{"passage_key": "quranenc:1:0", "id": "p1"}]
            else:
                raise AssertionError(f"unexpected resource: {resource}")
            return httpx.Response(200, json=result, request=httpx.Request(method, url))

        def close(self):
            pass

    passage = TafsirPassage("quranenc:1:0", "نص أصلي", {"quranenc_block": {"id": "1"}},
                            hashlib.sha256("نص أصلي".encode()).hexdigest())
    source = TafsirSource("arabic_saadi", "V1.0.0", "sha", ("rawsha",), {}, (passage,))
    rest = RestFake()
    repo = QuranEncRepository(supabase_url="https://example.supabase.co", secret_key="test-only", client=rest)
    result = repo.import_tafsir(source, title="test", author="test")
    assert result == {"seen": 1, "inserted": 1, "updated": 0, "skipped": 0}
    assert not any("quran_passage_metadata" in resource for _, resource, _ in rest.calls)
    inserted = next(body for _, resource, body in rest.calls if resource.startswith("source_passages?"))
    assert inserted[0]["original_text"] == passage.text
    assert inserted[0]["locator"] == passage.locator
    assert inserted[0]["passage_type"] == "tafsir"
    edition_patch = next(body for method, resource, body in rest.calls
                         if method == "PATCH" and resource == "source_editions")
    assert "rights_status" not in edition_patch
    assert "review_status" not in edition_patch
    assert "publication_status" not in edition_patch
    assert "Oral permission reported" in edition_patch["review_notes"]
    assert "Rights, scientific review, and publication are separate decisions" in edition_patch["review_notes"]


def test_repository_rerun_is_idempotent_and_stops_for_denied_edition():
    from app.knowledge.ingestion.quranenc_repository import QuranEncRepository
    from app.knowledge.ingestion.supabase_rest import SupabaseImportError

    class StatefulRestFake:
        def __init__(self):
            self.works = []
            self.editions = []
            self.passages = []
            self.runs = []
            self.serial = 0

        def _new(self, body):
            self.serial += 1
            return {**body, "id": f"row-{self.serial}"}

        def request(self, method, url, *, params=None, json=None, headers=None):
            resource = url.split("/rest/v1/", 1)[1]
            if resource == "source_works" and method == "GET":
                rows = self.works
            elif resource == "source_works" and method == "POST":
                row = self._new(json)
                self.works.append(row)
                rows = [row]
            elif resource == "source_editions" and method == "GET":
                rows = self.editions
            elif resource == "source_editions" and method == "POST":
                row = self._new(json)
                self.editions.append(row)
                rows = [row]
            elif resource == "source_editions" and method == "PATCH":
                self.editions[0].update(json)
                rows = []
            elif resource == "ingestion_runs" and method == "POST":
                row = self._new(json)
                self.runs.append(row)
                rows = [row]
            elif resource == "ingestion_runs" and method == "PATCH":
                rows = []
            elif resource == "source_passages" and method == "GET":
                rows = self.passages
            elif resource.startswith("source_passages?") and method == "POST":
                rows = []
                for passage in json:
                    old = next((row for row in self.passages
                                if row["passage_key"] == passage["passage_key"]), None)
                    if old is None:
                        old = self._new(passage)
                        self.passages.append(old)
                    else:
                        old.update(passage)
                    rows.append(old)
            else:
                raise AssertionError(f"unexpected request: {method} {resource}")
            return httpx.Response(200, json=rows, request=httpx.Request(method, url))

        def close(self):
            pass

    text = "same exact text"
    passage = TafsirPassage("quranenc:original-id:0", text,
                            {"quranenc_id": "original-id", "quranenc_block": {"id": "original-id", "text": text}},
                            hashlib.sha256(text.encode("utf-8")).hexdigest())
    source = TafsirSource("arabic_saadi", "V1.0.0", "source-sha", ("response-sha",), {}, (passage,))
    fake = StatefulRestFake()
    repo = QuranEncRepository(supabase_url="https://example.supabase.co", secret_key="test-only", client=fake)

    first = repo.import_tafsir(source, title="work title", author="author")
    second = repo.import_tafsir(source, title="work title", author="author")
    assert first == {"seen": 1, "inserted": 1, "updated": 0, "skipped": 0}
    assert second == {"seen": 1, "inserted": 0, "updated": 0, "skipped": 1}
    assert (len(fake.works), len(fake.editions), len(fake.passages), len(fake.runs)) == (1, 1, 1, 2)
    assert fake.passages[0]["locator"]["quranenc_id"] == "original-id"
    assert fake.editions[0]["rights_status"] == "approved"
    assert fake.editions[0]["review_status"] == "pending"
    assert fake.editions[0]["publication_status"] == "draft"
    assert "no written license" in fake.editions[0]["license_name"]
    assert "Oral permission reported" in fake.editions[0]["review_notes"]
    assert "Rights, scientific review, and publication are separate decisions" in fake.editions[0]["review_notes"]

    fake.editions[0]["rights_status"] = "approved"
    fake.editions[0]["review_status"] = "rejected"
    fake.editions[0]["publication_status"] = "published"
    third = repo.import_tafsir(source, title="work title", author="author")
    assert third == {"seen": 1, "inserted": 0, "updated": 0, "skipped": 1}
    assert fake.editions[0]["rights_status"] == "approved"
    assert fake.editions[0]["review_status"] == "rejected"
    assert fake.editions[0]["publication_status"] == "published"
    assert len(fake.runs) == 3

    fake.passages.append({"passage_key": "stale-key"})
    with pytest.raises(SupabaseImportError, match="absent from the current QuranEnc source"):
        repo.import_tafsir(source, title="work title", author="author")
    assert len(fake.runs) == 3
    fake.passages.pop()

    for rights_status, review_status, publication_status in (("denied", "pending", "draft"),
                                                              ("restricted", "pending", "draft"),
                                                              ("approved", "approved", "archived")):
        fake.editions[0]["rights_status"] = rights_status
        fake.editions[0]["review_status"] = review_status
        fake.editions[0]["publication_status"] = publication_status
        with pytest.raises(SupabaseImportError, match="restricted, denied, or archived"):
            repo.import_tafsir(source, title="work title", author="author")
    assert len(fake.runs) == 3
    assert len(fake.passages) == 1
