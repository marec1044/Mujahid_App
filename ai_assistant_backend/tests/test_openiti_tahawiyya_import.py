from __future__ import annotations

import builtins
import hashlib
import json
import re

import pytest

from app.knowledge.ingestion import openiti_tahawiyya as importer
from app.scripts import import_openiti_tahawiyya as cli


def _source():
    return importer.load_source()


def test_pinned_source_and_companion_metadata_hashes():
    source = _source()
    assert source.source_sha256 == importer.EXPECTED_SOURCE_SHA256
    assert source.yaml_sha256 == importer.EXPECTED_YAML_SHA256
    assert source.source_bytes == importer.EXPECTED_SOURCE_BYTES
    assert source.heading_count == 395
    manifest = json.loads(importer.MANIFEST_PATH.read_text(encoding="utf-8"))
    assert manifest["source"]["openiti_id"] == importer.OPENITI_ID


def test_passages_reassemble_exact_original_bytes_and_keep_positions():
    raw = importer.DEFAULT_SOURCE.read_bytes()
    source = _source()
    assert len(source.passages) == 395
    assert b"".join(p.raw_bytes for p in source.passages) == raw
    cursor = 0
    for p in source.passages:
        loc = p.locator
        assert loc["source_byte_start"] == cursor
        assert loc["source_byte_end_exclusive"] - cursor == len(p.raw_bytes)
        assert raw[cursor:loc["source_byte_end_exclusive"]] == p.raw_bytes
        assert p.text.encode("utf-8") == p.raw_bytes
        assert hashlib.sha256(p.raw_bytes).hexdigest() == p.content_sha256
        assert loc["preserves_original_bytes"] is True
        cursor = loc["source_byte_end_exclusive"]
    assert cursor == len(raw)


def test_passage_keys_unique_nonempty_and_replay_stable():
    one = _source()
    two = _source()
    keys1 = [p.passage_key for p in one.passages]
    keys2 = [p.passage_key for p in two.passages]
    assert keys1 == keys2
    assert len(keys1) == len(set(keys1)) == 395
    assert all(p.raw_bytes.strip() for p in one.passages)
    assert len({p.content_sha256 for p in one.passages}) == len(one.passages)


def test_utf8_page_markers_and_component_classification_are_preserved():
    raw = importer.DEFAULT_SOURCE.read_bytes()
    raw.decode("utf-8", errors="strict")
    source = _source()
    all_pages = [m for p in source.passages for m in p.locator["source_page_markers"]]
    all_ms = [m for p in source.passages for m in p.locator["source_manuscript_markers"]]
    assert len(all_pages) == 798
    assert len(all_ms) == 420
    assert sorted(m["source_byte_offset"] for m in all_pages) == [
        m.start() for m in re.finditer(rb"PageV\d{2}P\d{3}", raw)
    ]
    assert sorted(m["source_byte_offset"] for m in all_ms) == [
        m.start() for m in re.finditer(rb"\bms\d+\b", raw)
    ]
    assert source.passages[0].locator["component_classification"] == "commentary_preface"
    assert all("no explicit byte boundaries" in p.locator["classification_limit"] for p in source.passages)
    assert importer.summarize(source)["page_marker_gaps"] == {
        "V01": ["PageV01P326"], "V02": ["PageV02P627"]
    }


def test_header_pinned_edition_and_source_integrity_reject_tampering():
    raw = importer.DEFAULT_SOURCE.read_bytes()
    yaml_raw = importer.DEFAULT_YAML.read_bytes()
    with pytest.raises(importer.OpenITITahawiyyaValidationError, match="SHA-256"):
        importer.parse_source_bytes(raw[:-1] + bytes([raw[-1] ^ 1]), yaml_raw=yaml_raw)
    with pytest.raises(importer.OpenITITahawiyyaValidationError, match="valid UTF-8"):
        importer.parse_source_bytes(b"\xff" + raw[1:], yaml_raw=yaml_raw)


def test_dry_run_does_not_load_database_or_network_modules(capsys, monkeypatch):
    real_import = builtins.__import__
    def guarded(name, *args, **kwargs):
        if "supabase" in name.lower() or "repository" in name.lower() or name in {"httpx", "requests"}:
            raise AssertionError(f"Dry Run attempted to load network/database module: {name}")
        return real_import(name, *args, **kwargs)
    monkeypatch.setattr(builtins, "__import__", guarded)
    assert cli.main([]) == 0
    out = capsys.readouterr().out
    assert "No database client was loaded or contacted" in out
    summary = json.loads(out.removeprefix("Dry run passed: ").removesuffix(". No database client was loaded or contacted.\n"))
    assert summary["passages_expected"] == 395
    assert summary["passages_empty"] == summary["duplicate_passage_keys"] == summary["duplicate_passage_hashes"] == 0
    assert summary["byte_exact_reassembly"] is True
