from __future__ import annotations

import hashlib
from pathlib import Path
from typing import Any

import httpx
import pytest

from app.knowledge.ingestion.supabase_rest import SupabaseImportError, SupabaseKnowledgeRepository
from app.knowledge.ingestion.tanzil_quran import (
    DEFAULT_EXPECTED_COUNTS,
    EXPECTED_TOTAL_AYAHS,
    QuranSourceValidationError,
    import_parsed_quran,
    parse_tanzil_bytes,
    parse_tanzil_file,
)

TEST_COUNTS = {1: 2, 2: 1}


def test_expected_quran_coverage_has_114_surahs_and_6236_ayahs() -> None:
    assert len(DEFAULT_EXPECTED_COUNTS) == 114
    assert sum(DEFAULT_EXPECTED_COUNTS.values()) == EXPECTED_TOTAL_AYAHS == 6236


def test_parser_preserves_original_verse_text_exactly() -> None:
    exact_text = "  نَصٌّ تَجْرِيبِيٌّ۞  "
    raw = (
        "# Tanzil source header\r\n"
        f"1|1|{exact_text}\r\n"
        "1|2|نص تجريبي آخر\r\n"
        "2|1|نص تجريبي ثالث\r\n"
    ).encode("utf-8")

    parsed = parse_tanzil_bytes(raw, expected_counts=TEST_COUNTS)

    assert [verse.passage_key for verse in parsed.verses] == ["1:1", "1:2", "2:1"]
    assert parsed.verses[0].text == exact_text
    assert parsed.verses[0].content_sha256 == hashlib.sha256(exact_text.encode("utf-8")).hexdigest()
    assert parsed.source_sha256 == hashlib.sha256(raw).hexdigest()


@pytest.mark.parametrize(
    ("raw", "message"),
    [
        (b"1|1\n", "surah|ayah|text"),
        (b"x|1|test\n", "invalid surah number"),
        (b"1|x|test\n", "invalid ayah number"),
        (b"0|1|test\n", "valid surahs"),
        (b"1|0|test\n", "invalid ayah"),
        (b"1|1|   \n", "empty verse text"),
        (b"\xef\xbb\xbf1|1|test\n", "BOM"),
        (b"1|1|\xff\n", "valid UTF-8"),
    ],
)
def test_parser_rejects_invalid_format_and_numbers(raw: bytes, message: str) -> None:
    with pytest.raises(QuranSourceValidationError, match=message):
        parse_tanzil_bytes(raw, expected_counts=TEST_COUNTS)


def test_parser_reports_missing_ayahs_and_expected_counts() -> None:
    with pytest.raises(QuranSourceValidationError) as error:
        parse_tanzil_bytes(b"1|1|test\n2|1|test\n", expected_counts=TEST_COUNTS)
    assert "surah 1 has 1 rows; expected 2" in str(error.value)
    assert "missing verses (first 10): 1:2" in str(error.value)


def test_parser_reports_duplicate_ayahs() -> None:
    raw = b"1|1|first\n1|1|duplicate\n1|2|second\n2|1|third\n"
    with pytest.raises(QuranSourceValidationError, match="duplicate verses: 1:1"):
        parse_tanzil_bytes(raw, expected_counts=TEST_COUNTS)


def test_parser_rejects_out_of_order_verses() -> None:
    raw = b"1|2|second\n1|1|first\n2|1|third\n"
    with pytest.raises(QuranSourceValidationError, match="canonical surah and ayah order"):
        parse_tanzil_bytes(raw, expected_counts=TEST_COUNTS)


def test_missing_source_file_has_clear_message_and_is_not_created(tmp_path: Path) -> None:
    missing = tmp_path / "quran-uthmani.txt"
    with pytest.raises(FileNotFoundError, match="Add the original file"):
        parse_tanzil_file(missing, expected_counts=TEST_COUNTS)
    assert not missing.exists()


def test_dry_run_never_calls_repository() -> None:
    parsed = parse_tanzil_bytes(
        b"1|1|test one\n1|2|test two\n2|1|test three\n",
        expected_counts=TEST_COUNTS,
    )

    class ForbiddenRepository:
        def import_quran(self, source):
            raise AssertionError("dry run must not contact the database")

    summary = import_parsed_quran(parsed, repository=ForbiddenRepository(), dry_run=True)
    assert summary.dry_run is True
    assert summary.verses_seen == 3
    assert summary.verses_inserted == summary.verses_updated == summary.verses_skipped == 0


class FakePostgrestClient:
    def __init__(self, existing_text_hash: str, existing_source_hash: str):
        self.existing_text_hash = existing_text_hash
        self.existing_source_hash = existing_source_hash
        self.calls: list[tuple[str, str, Any]] = []

    def request(self, method: str, url: str, *, params=None, json=None, headers=None):
        resource = url.split("/rest/v1/", 1)[1]
        self.calls.append((method, resource, json))
        if resource == "source_works":
            payload = [{"id": "work-id"}]
        elif resource == "source_editions":
            payload = [{"id": "edition-id", "content_checksum": self.existing_source_hash}]
        elif resource.startswith("source_editions?"):
            payload = [{"id": "edition-id"}]
        elif resource == "ingestion_runs":
            payload = [{"id": "run-id"}] if method == "POST" else []
        elif resource == "source_passages":
            payload = [
                {"id": "passage-1", "passage_key": "1:1", "content_sha256": self.existing_text_hash}
            ]
        elif resource.startswith("quran_passage_metadata?"):
            payload = []
        else:
            raise AssertionError(f"unexpected PostgREST resource: {resource}")
        return httpx.Response(200, json=payload, request=httpx.Request(method, url))

    def close(self):
        pass


def test_database_rerun_skips_unchanged_passage_and_upserts_metadata() -> None:
    parsed = parse_tanzil_bytes(b"1|1|synthetic test verse\n", expected_counts={1: 1})
    fake = FakePostgrestClient(parsed.verses[0].content_sha256, parsed.source_sha256)
    repository = SupabaseKnowledgeRepository(
        supabase_url="https://example.supabase.co",
        secret_key="test-only-key",
        client=fake,
    )

    summary = repository.import_quran(parsed)

    assert summary.verses_seen == summary.verses_skipped == 1
    assert summary.verses_inserted == summary.verses_updated == 0
    assert not any(
        method == "POST" and resource.startswith("source_passages?")
        for method, resource, _ in fake.calls
    )
    assert sum(resource.startswith("quran_passage_metadata?") for _, resource, _ in fake.calls) == 1
    repository.close()


def test_database_error_is_sanitized_and_does_not_include_response_body() -> None:
    class ErrorClient:
        def request(self, *args, **kwargs):
            return httpx.Response(
                403,
                json={"message": "permission denied"},
                request=httpx.Request("GET", "https://example.test"),
            )

        def close(self):
            pass

    repository = SupabaseKnowledgeRepository(
        supabase_url="https://example.supabase.co",
        secret_key="test-only-secret",
        client=ErrorClient(),
    )
    with pytest.raises(SupabaseImportError, match="HTTP 403") as error:
        repository._request("GET", "source_works")
    assert "test-only-secret" not in str(error.value)
    assert "permission denied" not in str(error.value)
    repository.close()
