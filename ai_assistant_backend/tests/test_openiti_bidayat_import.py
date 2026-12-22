from __future__ import annotations

import builtins
import hashlib
import json
import re
from pathlib import Path

import pytest

from app.knowledge.ingestion import openiti_bidayat as importer
from app.knowledge.ingestion.openiti_bidayat_repository import OpenITIBidayatRepository
from app.scripts import import_openiti_bidayat as cli


def _source() -> importer.ParsedBidayatSource:
    return importer.load_source_file()


def test_pinned_source_is_reconstructed_from_432_nonempty_unique_arabic_passages() -> None:
    source = _source()
    original = importer.DEFAULT_SOURCE.read_bytes()
    assert source.source_sha256 == hashlib.sha256(original).hexdigest() == importer.EXPECTED_SOURCE_SHA256
    assert len(source.passages) == source.structural_heading_count == 432
    assert source.book_heading_count == 72
    assert len({item.passage_key for item in source.passages}) == 432
    assert len({item.content_sha256 for item in source.passages}) == 432
    assert all(item.raw_bytes and item.text.strip() for item in source.passages)
    assert all(re.search(r"[\u0600-\u06ff]", item.text) for item in source.passages)
    assert b"".join(item.raw_bytes for item in source.passages) == original
    assert source.passages[0].locator["openiti_header_included"] is True
    assert all(item.locator["preserves_original_bytes"] is True for item in source.passages)
    assert all(item.locator["heading_raw"] in item.locator["heading_path"] for item in source.passages)
    assert source.rights_status == "pending"


def test_page_reset_is_flagged_without_reordering_or_rewriting_source() -> None:
    source = _source()
    flagged = [item for item in source.passages if item.locator.get("review_flags")]
    assert len(flagged) == 2
    finding = flagged[0].locator["review_flags"][0]
    assert finding["previous_marker"]["marker"] == "PageV01P005"
    assert [item["marker"] for item in finding["reset_markers"]] == [
        "PageV01P001", "PageV01P002", "PageV01P003", "PageV01P004",
    ]
    assert finding["resumption_marker"]["marker"] == "PageV01P005"
    assert finding["source_order_changed"] is False
    assert "do not sort, delete, renumber, or normalize" in finding["proposed_treatment"]
    assert {item["marker"] for passage in flagged for item in passage.locator["source_page_markers"]} >= {
        "PageV01P001", "PageV01P004", "PageV01P005",
    }


def test_rights_decision_cannot_promote_pending_without_explicit_evidence() -> None:
    source = _source()
    with pytest.raises(importer.RightsDecisionError, match="remains pending"):
        importer.validate_rights_decision_data({"rights_status": "pending"}, source)


def test_rights_decision_gate_is_bound_to_source_and_all_license_terms() -> None:
    source = _source()
    decision = {
        "rights_status": "approved",
        "source_sha256": source.source_sha256,
        "commit": source.commit,
        "license_name": importer.LICENSE_NAME,
        "use_scope": "test fixture only",
        "decision_basis": "test fixture only; not a real rights decision",
        "attribution_acknowledged": True,
        "noncommercial_acknowledged": True,
        "sharealike_acknowledged": True,
    }
    assert importer.validate_rights_decision_data(decision, source) == decision
    decision["source_sha256"] = "0" * 64
    with pytest.raises(importer.RightsDecisionError, match="does not match"):
        importer.validate_rights_decision_data(decision, source)


def test_dry_run_is_repeatable_and_does_not_import_database_modules(monkeypatch, capsys) -> None:
    real_import = builtins.__import__
    blocked_names = (
        "openiti_bidayat_repository", "supabase_rest", "dotenv", "httpx",
    )

    def guarded_import(name, *args, **kwargs):
        if any(name.endswith(blocked) for blocked in blocked_names):
            raise AssertionError(f"Dry Run attempted to import database dependency {name!r}")
        return real_import(name, *args, **kwargs)

    monkeypatch.setattr(builtins, "__import__", guarded_import)
    summaries = []
    for _ in range(2):
        assert cli.main([]) == 0
        output = capsys.readouterr().out
        assert "Dry run passed" in output
        assert "Database was not contacted" in output
        payload = output.removeprefix("Dry run passed: ").split(". Database was not contacted.", 1)[0]
        summaries.append(json.loads(payload))
    assert summaries[0] == summaries[1]
    assert summaries[0]["passages"] == 432
    assert summaries[0]["duplicate_passage_keys"] == 0
    assert summaries[0]["duplicate_content_hashes"] == 0
    assert summaries[0]["empty_passages"] == 0
    assert summaries[0]["rights_status"] == "approved"
    assert summaries[0]["rights_decision_basis"] == (
        "Project owner instruction in this conversation. No personal name, decision date, or separate evidence document was provided."
    )
    assert summaries[0]["database_contacted"] is False


class MemoryPostgrest:
    """Small in-memory PostgREST fake; no HTTP client or network is involved."""

    def __init__(self) -> None:
        self.tables: dict[str, list[dict]] = {
            "source_works": [],
            "source_editions": [],
            "source_passages": [],
            "ingestion_runs": [],
        }

    def _request(self, method, resource, *, params=None, json_body=None, prefer=None):
        table = resource.split("?", 1)[0]
        rows = self.tables[table]
        params = params or {}
        if method == "GET":
            if params.get("limit") == "0":
                return []
            filtered = rows
            for field, value in params.items():
                if value.startswith("eq."):
                    filtered = [row for row in filtered if str(row.get(field)) == value[3:]]
            if params.get("order") == "passage_key.asc":
                filtered = sorted(filtered, key=lambda row: row["passage_key"])
            offset = int(params.get("offset", "0"))
            limit = int(params.get("limit", str(len(filtered))))
            return [dict(row) for row in filtered[offset:offset + limit]]
        if method == "POST":
            incoming = json_body if isinstance(json_body, list) else [json_body]
            result = []
            for item in incoming:
                if table == "source_editions":
                    prior = next((row for row in rows if (
                        row.get("source_work_id"), row.get("edition_key")
                    ) == (item.get("source_work_id"), item.get("edition_key"))), None)
                elif table == "source_passages":
                    prior = next((row for row in rows if (
                        row.get("source_edition_id"), row.get("passage_key")
                    ) == (item.get("source_edition_id"), item.get("passage_key"))), None)
                else:
                    prior = None
                if prior:
                    result.append(dict(prior))
                    continue
                row = {**item, "id": f"{table}-{len(rows) + 1}"}
                rows.append(row)
                result.append(dict(row))
            return result
        if method == "PATCH":
            for row in rows:
                if str(row.get("id")) == params.get("id", "")[3:]:
                    row.update(json_body)
            return []
        raise AssertionError((method, resource))


def test_repository_rerun_does_not_duplicate_source_rows() -> None:
    source = _source()
    fake = MemoryPostgrest()
    repository = object.__new__(OpenITIBidayatRepository)
    repository._request = fake._request
    repository._rights_decision = {
        "use_scope": "in-memory unit-test fixture; no rights conclusion",
        "decision_basis": "test fixture only; not a real rights decision",
        "rights_status": "approved",
        "source_sha256": source.source_sha256,
        "commit": source.commit,
        "license_name": importer.LICENSE_NAME,
        "attribution_acknowledged": True,
        "noncommercial_acknowledged": True,
        "sharealike_acknowledged": True,
    }
    first = repository.import_source(source)
    second = repository.import_source(source)
    assert first["passages_inserted"] == 432
    assert second["passages_inserted"] == 0
    assert second["passages_skipped"] == 432
    assert len(fake.tables["source_works"]) == 1
    assert len(fake.tables["source_editions"]) == 1
    assert len(fake.tables["source_passages"]) == 432
    assert all(row["rights_status"] == "approved" for row in fake.tables["source_editions"])
    assert all(row["passage_type"] == "book" for row in fake.tables["source_passages"])
    assert b"".join(
        row["original_text"].encode("utf-8")
        for row in sorted(fake.tables["source_passages"], key=lambda item: item["passage_key"])
    ) == b"".join(item.raw_bytes for item in source.passages)
    assert not any(name.startswith("fiqh_") for name in fake.tables)
