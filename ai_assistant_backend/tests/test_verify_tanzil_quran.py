from __future__ import annotations

import hashlib

import pytest

from app.knowledge.ingestion.tanzil_quran import ParsedQuran, QuranVerse
from app.knowledge.ingestion.verify_tanzil_quran import (
    REQUIRED_COLUMNS,
    ReadOnlyVerificationError,
    introspect_knowledge_schema,
    verify_tanzil_rows,
)


class FakeReadOnlyClient:
    def __init__(self, *, passages=None, metadata=None):
        self.calls = []
        self.passages = passages if passages is not None else [
            {
                "id": "passage-1", "source_edition_id": "edition-1", "passage_key": "1:1",
                "passage_type": "quran", "original_text": "Original  one", "locator": {"surah_number": 1, "ayah_number": 1},
                "content_sha256": hashlib.sha256("Original  one".encode()).hexdigest(),
            },
            {
                "id": "passage-2", "source_edition_id": "edition-1", "passage_key": "1:2",
                "passage_type": "quran", "original_text": "Original two", "locator": {"surah_number": 1, "ayah_number": 2},
                "content_sha256": hashlib.sha256("Original two".encode()).hexdigest(),
            },
        ]
        self.metadata = metadata if metadata is not None else [
            {"passage_id": "passage-1", "source_edition_id": "edition-1", "passage_type": "quran", "surah_number": 1, "ayah_number": 1},
            {"passage_id": "passage-2", "source_edition_id": "edition-1", "passage_type": "quran", "surah_number": 1, "ayah_number": 2},
        ]

    def get_json(self, resource, *, params=None):
        self.calls.append((resource, params or {}))
        if resource == "":
            return {"definitions": {table: {"properties": {col: {} for col in cols}} for table, cols in REQUIRED_COLUMNS.items()}}
        if resource == "source_editions":
            return [{"id": "edition-1", "edition_key": "tanzil-uthmani-v1.1-hafs"}]
        if resource == "source_passages":
            rows = self.passages
        elif resource == "quran_passage_metadata":
            rows = self.metadata
        else:
            raise AssertionError(f"Unexpected REST resource: {resource}")
        offset = int((params or {}).get("offset", "0"))
        limit = int((params or {}).get("limit", str(len(rows))))
        return rows[offset:offset + limit]


@pytest.fixture
def source():
    verses = (
        QuranVerse(1, 1, "Original  one", hashlib.sha256("Original  one".encode()).hexdigest()),
        QuranVerse(1, 2, "Original two", hashlib.sha256("Original two".encode()).hexdigest()),
    )
    return ParsedQuran(verses, hashlib.sha256(b"test source bytes").hexdigest())


def test_introspects_exposed_columns_before_comparison():
    client = FakeReadOnlyClient()
    schema = introspect_knowledge_schema(client)
    assert schema == REQUIRED_COLUMNS
    assert client.calls == [("", {})]


def test_exact_text_and_relations_pass_and_paginates(source):
    client = FakeReadOnlyClient()
    schema = introspect_knowledge_schema(client)
    report = verify_tanzil_rows(source, schema=schema, client=client, page_size=1)
    assert report.passed
    assert report.matched == 2
    assert report.stored_passages == report.stored_metadata == 2
    assert all(call[0] in {"", "source_editions", "source_passages", "quran_passage_metadata"} for call in client.calls)
    assert len([call for call in client.calls if call[0] == "source_passages"]) == 3


def test_text_mismatch_reports_coordinates_and_hashes_only(source):
    passages = FakeReadOnlyClient().passages
    passages[0] = {**passages[0], "original_text": "Changed private text"}
    client = FakeReadOnlyClient(passages=passages)
    schema = introspect_knowledge_schema(client)
    report = verify_tanzil_rows(source, schema=schema, client=client)
    payload = str(report.as_dict())
    assert not report.passed
    assert report.text_mismatches[0]["coordinate"] == "1:1"
    assert "Changed private text" not in payload
    assert "Original  one" not in payload


def test_missing_metadata_is_reported(source):
    client = FakeReadOnlyClient(metadata=[])
    schema = introspect_knowledge_schema(client)
    report = verify_tanzil_rows(source, schema=schema, client=client)
    assert "metadata 1:1" in report.missing
    assert "metadata 1:2" in report.missing


def test_duplicate_ayah_rows_are_reported(source):
    client = FakeReadOnlyClient()
    client.metadata.append(dict(client.metadata[0]))
    schema = introspect_knowledge_schema(client)
    report = verify_tanzil_rows(source, schema=schema, client=client)
    assert "metadata 1:1 (2 rows)" in report.duplicates


def test_missing_actual_schema_column_fails_before_data_reads(source):
    client = FakeReadOnlyClient()
    schema = {table: set(columns) for table, columns in REQUIRED_COLUMNS.items()}
    schema["source_passages"].remove("original_text")
    with pytest.raises(ReadOnlyVerificationError, match="original_text"):
        verify_tanzil_rows(source, schema=schema, client=client)
    assert client.calls == []
