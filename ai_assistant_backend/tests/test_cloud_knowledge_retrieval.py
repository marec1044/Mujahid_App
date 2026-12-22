from __future__ import annotations

import asyncio
import hashlib
import json
import logging
import sqlite3
import time
import threading
import sys
from pathlib import Path
from urllib.parse import parse_qs
from types import SimpleNamespace

import httpx
import pytest
from fastapi.testclient import TestClient

from app.knowledge.retrieval import cloud_provider as cloud_provider_module
from app.knowledge.ingestion.supabase_rest import SupabaseImportError, SupabaseKnowledgeRepository
from app.knowledge.retrieval.cloud_provider import (
    CacheDiagnostics,
    CloudKnowledgeRetrievalProvider,
    CloudRecordValidationError,
    CloudRetrievalSettings,
    RetrievalOptions,
    RetrievalResult,
    RefreshReport,
    RetrievalStatus,
    SupabaseCloudCorpusReader,
    normalize_cloud_passage,
)
from app.knowledge.retrieval.local_retriever import LocalKnowledgeRetriever
from app.scripts import verify_cloud_retrieval_readonly as full_verifier
from app.infrastructure.gemini_provider import GeminiProvider
from app.main import create_app


def _row(pid: str, *, rights="approved", review="approved", publication="published", text=None):
    return {
        "id": pid,
        "source_edition_id": "00000000-0000-0000-0000-000000000010",
        "passage_key": f"key-{pid}", "passage_type": "hadith", "language_code": "ar",
        "original_text": text if text is not None else "token intention evidence",
        "locator": {"heading_breadcrumb": ["\u0643\u062a\u0627\u0628", "\u0628\u0627\u0628"]},
        "content_sha256": hashlib.sha256((text if text is not None else "token intention evidence").encode("utf-8")).hexdigest(),
        "source_editions": {
            "id": "00000000-0000-0000-0000-000000000010",
            "source_work_id": "00000000-0000-0000-0000-000000000020",
            "edition_key": "fixture-edition", "edition_title": "\u0637\u0628\u0639\u0629", "publisher": None,
            "editor_or_verifier": None, "publication_year": None, "source_uri": None,
            "license_name": None, "license_uri": None, "rights_status": rights,
            "review_status": review, "publication_status": publication,
            "source_works": {"id": "00000000-0000-0000-0000-000000000020", "title": "\u0635\u062d\u064a\u062d",
                             "original_title": None, "author_display": "\u0645\u0624\u0644\u0641", "language_code": "ar", "work_type": "hadith"},
        },
        "quran_passage_metadata": None,
        "hadith_metadata": {"passage_id": pid, "source_edition_id": "00000000-0000-0000-0000-000000000010",
                            "passage_type": "hadith", "numbering_scheme": "fixture", "hadith_number": "1",
                            "alternate_numbers": [], "book_reference": "\u0643\u062a\u0627\u0628", "chapter_reference": "\u0628\u0627\u0628",
                            "narrator_text": None, "hadith_assessments": []},
        "passage_taxonomies": [{"taxonomy": {"id": "tax-1", "code": "faith", "label": "الإيمان", "parent_id": None, "description": None}}],
    }


class FakeRepository:
    def __init__(self, rows=None, surahs=None, fail_after=None):
        self.rows = list(rows or [])
        self.surahs = list(surahs or [{"surah_number": 1, "name_arabic": "الفاتحة", "name_transliteration": "Al-Fatihah", "ayah_count": 7, "revelation_type": "meccan", "revelation_order": 5}])
        self.fail_after = fail_after
        self.ignore_eligibility = False
        self.closed = False
        self.calls = []
        self.max_page = 0

    def close(self):
        self.closed = True

    def read_page(self, resource, *, params, exact_count=False):
        from types import SimpleNamespace
        self.calls.append((resource, dict(params), exact_count))
        limit = int(params.get("limit", "1000"))
        if resource == "quran_surahs":
            all_rows = sorted(self.surahs, key=lambda row: row["surah_number"])
            cursor = params.get("surah_number", "").removeprefix("gt.")
            if cursor:
                all_rows = [r for r in all_rows if r["surah_number"] > int(cursor)]
        else:
            if not self.ignore_eligibility:
                assert params.get("source_editions.rights_status") == "eq.approved"
                assert params.get("source_editions.review_status") == "eq.approved"
                assert params.get("source_editions.publication_status") == "eq.published"
            all_rows = [r for r in self.rows if self.ignore_eligibility or (r["source_editions"].get("rights_status"), r["source_editions"].get("review_status"), r["source_editions"].get("publication_status")) == ("approved", "approved", "published")]
            all_rows.sort(key=lambda row: row["id"])
            cursor = params.get("id", "").removeprefix("gt.")
            if cursor:
                all_rows = [r for r in all_rows if r["id"] > cursor]
        self.max_page = max(self.max_page, min(limit, len(all_rows)))
        rows = all_rows[:limit]
        if resource == "source_passages" and self.fail_after is not None and len(self.calls) > self.fail_after:
            raise RuntimeError("synthetic read failure")
        return SimpleNamespace(rows=rows, total_count=len(all_rows) if exact_count else None)


def _settings(path: Path, *, page=2):
    return CloudRetrievalSettings(
        "https://example.supabase.co", "not-a-real-secret", path, page, 3
    )


def test_eligibility_filters_are_in_every_passage_database_query_and_paginate_without_offset():
    repo = FakeRepository([_row(f"00000000-0000-0000-0000-{i:012d}") for i in range(1, 6)] + [
        _row("00000000-0000-0000-0000-000000000099", rights="pending"),
        _row("00000000-0000-0000-0000-000000000100", review="pending"),
        _row("00000000-0000-0000-0000-000000000101", publication="draft"),
    ])
    reader = SupabaseCloudCorpusReader(repo, page_size=2)
    records = list(reader.iter_eligible_records())
    assert len(records) == 5
    assert reader.stats.pages == 3
    assert repo.max_page <= 2
    passage_calls = [params for resource, params, _ in repo.calls if resource == "source_passages"]
    assert len(passage_calls) == 5  # count, 3 bounded keyset pages, final count
    assert all(params.get("source_editions.rights_status") == "eq.approved" for params in passage_calls)
    assert all("offset" not in params for params in passage_calls)


def test_unexpected_or_missing_status_returned_by_database_fails_refresh():
    repo = FakeRepository([_row("00000000-0000-0000-0000-000000000001", rights="unknown")])
    reader = SupabaseCloudCorpusReader(repo, page_size=2)
    # A misbehaving/misconfigured API that returns a row despite the filter must not cache it.
    repo.ignore_eligibility = True
    with pytest.raises(ValueError, match="ineligible edition"):
        list(reader.iter_eligible_records())


def test_missing_status_from_misconfigured_database_response_fails_explicitly():
    row = _row("00000000-0000-0000-0000-000000000001")
    del row["source_editions"]["review_status"]
    repo = FakeRepository([row])
    repo.ignore_eligibility = True
    with pytest.raises(ValueError, match="ineligible edition"):
        list(SupabaseCloudCorpusReader(repo).iter_eligible_records())


def test_existing_postgrest_adapter_exposes_get_only_bounded_page_and_exact_count():
    requests = []
    def handler(request):
        requests.append(request)
        return httpx.Response(200, headers={"Content-Range": "0-1/9"}, json=[{"id": "a"}, {"id": "b"}])
    client = httpx.Client(transport=httpx.MockTransport(handler))
    repository = SupabaseKnowledgeRepository(supabase_url="https://example.supabase.co", secret_key="hidden", client=client)
    page = repository.read_page("source_passages", params={"select": "id", "limit": "2"}, exact_count=True)
    assert len(page.rows) == 2 and page.total_count == 9
    assert requests[0].method == "GET"
    assert requests[0].headers["prefer"] == "count=exact"
    repository.close()


def test_postgrest_wire_request_encodes_filters_embedding_profiles_and_count_without_leaking_secret(caplog):
    secret = "wire-test-secret-do-not-log"
    requests = []

    def handler(request):
        requests.append(request)
        return httpx.Response(200, headers={"Content-Range": "*/0"}, json=[])

    repository = SupabaseKnowledgeRepository(
        supabase_url="https://example.supabase.co",
        secret_key=secret,
        transport=httpx.MockTransport(handler),
    )
    params = {
        "select": "id,source_editions!inner(id,source_works!inner(id,title))",
        "order": "id.asc",
        "limit": "2",
        "id": "gt.00000000-0000-0000-0000-000000000010",
        "source_editions.rights_status": "eq.approved",
        "source_editions.review_status": "eq.approved",
        "source_editions.publication_status": "eq.published",
    }
    page = repository.read_page("source_passages", params=params, exact_count=True)
    assert page.rows == [] and page.total_count == 0
    request = requests[0]
    assert request.method == "GET"
    assert request.headers["accept-profile"] == "knowledge"
    assert request.headers["content-profile"] == "knowledge"
    assert request.headers["prefer"] == "count=exact"
    assert request.headers["apikey"] == secret
    query = parse_qs(request.url.query.decode("ascii"))
    for key, value in params.items():
        assert query[key] == [value]
    assert "source_editions!inner" in query["select"][0]
    assert secret not in caplog.text
    repository.close()


def test_postgrest_http_errors_do_not_expose_credentials_or_response_body(caplog):
    secret = "http-test-secret-do-not-log"

    def handler(request):
        return httpx.Response(401, text=f"rejected {secret}")

    repository = SupabaseKnowledgeRepository(
        supabase_url="https://example.supabase.co", secret_key=secret,
        transport=httpx.MockTransport(handler),
    )
    with pytest.raises(SupabaseImportError) as captured:
        repository.read_page("source_passages", params={"select": "id"})
    assert "HTTP 401" in str(captured.value)
    assert secret not in str(captured.value)
    assert secret not in caplog.text
    repository.close()


def test_original_text_identity_metadata_hash_and_taxonomy_are_preserved():
    text = "\u0645\u0631\u062d\u0628\u0627  \n"
    row = _row("00000000-0000-0000-0000-000000000001", text=text)
    repo = FakeRepository([row])
    record = next(SupabaseCloudCorpusReader(repo).iter_eligible_records())
    assert record["passage"]["original_text"] == text
    assert record["passage"]["id"] == row["id"]
    assert record["edition"]["id"] == row["source_edition_id"]
    assert record["work"]["id"] == row["source_editions"]["source_work_id"]
    assert record["passage"]["content_sha256"] == hashlib.sha256(text.encode("utf-8")).hexdigest()
    assert record["taxonomies"][0]["taxonomy"]["code"] == "faith"


@pytest.mark.parametrize("text", ["مَرْحَبًا\u0654", "first\r\nsecond\rthird\n"])
def test_utf8_hash_contract_preserves_arabic_and_exact_line_endings(text):
    row = _row("00000000-0000-0000-0000-000000000001", text=text)
    normalized = normalize_cloud_passage(row, {})
    assert normalized["passage"]["original_text"] == text
    assert normalized["passage"]["content_sha256"] == hashlib.sha256(text.encode("utf-8")).hexdigest()


def test_null_content_hash_is_allowed_by_optional_schema_contract():
    row = _row("00000000-0000-0000-0000-000000000001")
    row["content_sha256"] = None
    assert normalize_cloud_passage(row, {})["passage"]["content_sha256"] is None


@pytest.mark.parametrize("bad_hash", ["", "not-a-sha256", "0" * 64])
def test_non_null_invalid_or_mismatching_content_hash_is_rejected(bad_hash):
    row = _row("00000000-0000-0000-0000-000000000001")
    row["content_sha256"] = bad_hash
    with pytest.raises(ValueError, match="content_sha256"):
        normalize_cloud_passage(row, {})


def test_validation_failure_has_stable_safe_diagnostic_and_remains_value_error(caplog):
    dynamic_text = "private passage text unique-token-123"
    row = _row("00000000-0000-0000-0000-000000000001", text=dynamic_text)
    row["content_sha256"] = "0" * 64
    with pytest.raises(ValueError) as caught:
        normalize_cloud_passage(row, {})
    assert isinstance(caught.value, CloudRecordValidationError)
    assert caught.value.rule_id == "PASSAGE_HASH_MISMATCH"
    assert caught.value.field == "content_sha256"
    assert caught.value.expected == "sha256_of_original_text_utf8"
    assert caught.value.actual_category == "digest_mismatch"
    assert dynamic_text not in str(caught.value)
    assert dynamic_text not in caplog.text


@pytest.mark.parametrize("mutation,rule,field,expected", [
    (lambda row: row.update(original_text="   "), "PASSAGE_TEXT_REQUIRED", "original_text", "non_blank_string"),
    (lambda row: row.update(source_edition_id=None), "PASSAGE_IDENTITY_REQUIRED", "source_edition_id", "non_empty_string"),
    (lambda row: row["source_editions"].update(id="mismatch"), "PASSAGE_EDITION_ID_MISMATCH", "source_edition_id", "same_id_as_embedded_edition"),
    (lambda row: row["source_editions"].update(source_work_id="mismatch"), "EDITION_WORK_ID_MISMATCH", "source_work_id", "same_id_as_embedded_work"),
    (lambda row: row["source_editions"].update(rights_status="pending"), "EDITION_INELIGIBLE", "rights_status/review_status/publication_status", "approved/approved/published"),
    (lambda row: row["source_editions"].update(source_works=None), "RELATION_SHAPE", "source_works", "object"),
    (lambda row: row.update(passage_taxonomies=[{"taxonomy": {"id": "x", "code": "x", "label": ""}}]), "TAXONOMY_IDENTITY_REQUIRED", "taxonomy.id/code/label", "non_empty_strings"),
])
def test_validation_rule_identifiers_are_stable(mutation, rule, field, expected):
    row = _row("00000000-0000-0000-0000-000000000001")
    mutation(row)
    with pytest.raises(CloudRecordValidationError) as caught:
        normalize_cloud_passage(row, {})
    assert (caught.value.rule_id, caught.value.field, caught.value.expected) == (rule, field, expected)


def test_valid_uppercase_content_hash_is_accepted():
    text = "نص عربي"
    row = _row("00000000-0000-0000-0000-000000000001", text=text)
    row["content_sha256"] = hashlib.sha256(text.encode("utf-8")).hexdigest().upper()
    assert normalize_cloud_passage(row, {})["passage"]["content_sha256"] == row["content_sha256"]


def test_quran_metadata_identity_and_type_are_validated():
    row = _row("00000000-0000-0000-0000-000000000001")
    row["passage_type"] = "quran"
    row["hadith_metadata"] = None
    row["quran_passage_metadata"] = {
        "passage_id": row["id"], "source_edition_id": row["source_edition_id"],
        "passage_type": "quran", "surah_number": 1, "ayah_number": 1,
    }
    result = normalize_cloud_passage(row, {1: {"surah_number": 1, "name_arabic": "الفاتحة"}})
    assert result["quran_metadata"]["passage_id"] == row["id"]


def _quran_metadata(row):
    return {
        "passage_id": row["id"], "source_edition_id": row["source_edition_id"],
        "passage_type": "quran", "surah_number": 1, "ayah_number": 1,
    }


def test_non_quran_passage_accepts_empty_quran_metadata_relationship():
    row = _row("00000000-0000-0000-0000-000000000001")
    row["quran_passage_metadata"] = []
    assert normalize_cloud_passage(row, {})["quran_metadata"] is None


def test_none_and_empty_list_both_mean_no_optional_related_record():
    row = _row("00000000-0000-0000-0000-000000000001")
    row["quran_passage_metadata"] = None
    row["hadith_metadata"] = None
    first = normalize_cloud_passage(row, {})
    row["quran_passage_metadata"] = []
    row["hadith_metadata"] = []
    second = normalize_cloud_passage(row, {})
    assert first["quran_metadata"] is second["quran_metadata"] is None
    assert first["hadith_metadata"] is second["hadith_metadata"] is None


def test_quran_passage_requires_exactly_one_matching_metadata_record():
    row = _row("00000000-0000-0000-0000-000000000001")
    row["passage_type"] = "quran"
    row["hadith_metadata"] = []
    row["quran_passage_metadata"] = [_quran_metadata(row)]
    result = normalize_cloud_passage(row, {1: {"surah_number": 1, "name_arabic": "الفاتحة"}})
    assert result["quran_metadata"]["passage_id"] == row["id"]


def test_quran_passage_rejects_missing_metadata_for_none_or_empty_list():
    for missing in (None, []):
        row = _row("00000000-0000-0000-0000-000000000001")
        row["passage_type"] = "quran"
        row["hadith_metadata"] = []
        row["quran_passage_metadata"] = missing
        with pytest.raises(CloudRecordValidationError) as caught:
            normalize_cloud_passage(row, {})
        assert caught.value.rule_id == "QURAN_METADATA_REQUIRED"


def test_hadith_passage_accepts_exactly_one_matching_metadata_record():
    row = _row("00000000-0000-0000-0000-000000000001")
    result = normalize_cloud_passage(row, {})
    assert result["hadith_metadata"]["passage_id"] == row["id"]


def test_hadith_passage_accepts_missing_metadata_because_schema_does_not_require_reverse_row():
    row = _row("00000000-0000-0000-0000-000000000001")
    row["hadith_metadata"] = []
    assert normalize_cloud_passage(row, {})["hadith_metadata"] is None


@pytest.mark.parametrize("kind", ["quran", "hadith"])
def test_duplicate_metadata_rows_are_rejected(kind):
    row = _row("00000000-0000-0000-0000-000000000001")
    if kind == "quran":
        row["passage_type"] = "quran"
        row["hadith_metadata"] = []
        row["quran_passage_metadata"] = [_quran_metadata(row), _quran_metadata(row)]
        field = "quran_passage_metadata"
    else:
        row["hadith_metadata"] = [row["hadith_metadata"], dict(row["hadith_metadata"])]
        field = "hadith_metadata"
    with pytest.raises(CloudRecordValidationError) as caught:
        normalize_cloud_passage(row, {1: {"surah_number": 1}} if kind == "quran" else {})
    assert caught.value.rule_id == "RELATION_CARDINALITY"
    assert caught.value.field == field


def test_non_hadith_passage_accepts_empty_hadith_metadata_relationship():
    row = _row("00000000-0000-0000-0000-000000000001")
    row["passage_type"] = "tafsir"
    row["quran_passage_metadata"] = []
    row["hadith_metadata"] = []
    assert normalize_cloud_passage(row, {})["hadith_metadata"] is None


def test_fts_probe_uses_a_term_from_the_built_index_without_exposing_it(caplog, capsys):
    secret_term = "privateprobevocab"
    record = normalize_cloud_passage(
        _row("00000000-0000-0000-0000-000000000001", text=f"alpha {secret_term} beta"), {}
    )
    retriever = LocalKnowledgeRetriever([record])
    try:
        assert retriever.probe_indexed_term() >= 1
        assert secret_term not in caplog.text
        captured = capsys.readouterr()
        assert secret_term not in captured.out
        assert secret_term not in captured.err
    finally:
        retriever.close()


def test_fts_probe_fails_when_index_contains_no_valid_terms():
    record = normalize_cloud_passage(_row("00000000-0000-0000-0000-000000000001", text="!!! ???"), {})
    retriever = LocalKnowledgeRetriever([record])
    try:
        assert retriever.probe_indexed_term() == 0
    finally:
        retriever.close()


def test_failed_staging_fts_probe_never_replaces_existing_active_cache(tmp_path):
    rows = [_row("00000000-0000-0000-0000-000000000001", text="valid searchable content")]
    provider = CloudKnowledgeRetrievalProvider(_settings(tmp_path), lambda: FakeRepository(rows))
    first = asyncio.run(provider.refresh())
    assert first.outcome == "success" and first.fts_probe_hits >= 1
    active_before = (tmp_path / "active.json").read_bytes()

    rows[0] = _row("00000000-0000-0000-0000-000000000001", text="!!! ???")
    failed = asyncio.run(provider.refresh())
    assert failed.outcome == "failed"
    assert failed.failure_category == "ValueError"
    assert (tmp_path / "active.json").read_bytes() == active_before
    assert provider.active_cache_path == tmp_path / json.loads(active_before)["filename"]


def test_fts_probe_runs_before_active_manifest_replacement(tmp_path, monkeypatch):
    rows = [_row("00000000-0000-0000-0000-000000000001", text="first searchable content")]
    provider = CloudKnowledgeRetrievalProvider(_settings(tmp_path), lambda: FakeRepository(rows))
    assert asyncio.run(provider.refresh()).outcome == "success"
    active_before = (tmp_path / "active.json").read_bytes()
    rows[0] = _row("00000000-0000-0000-0000-000000000001", text="second searchable content")
    original_probe = LocalKnowledgeRetriever.probe_indexed_term
    observed = []

    def probe_before_activation(self):
        observed.append((tmp_path / "active.json").read_bytes() == active_before)
        return original_probe(self)

    monkeypatch.setattr(LocalKnowledgeRetriever, "probe_indexed_term", probe_before_activation)
    report = asyncio.run(provider.refresh())
    assert report.outcome == "success" and report.fts_probe_hits >= 1
    assert observed == [True]
    assert (tmp_path / "active.json").read_bytes() != active_before


class _FullVerifierProvider:
    def __init__(self, cache_dir, *, refresh_outcome="success", bad_hash=False, index_active=True,
                 fts_probe_hits=1):
        self._settings = type("Settings", (), {"cache_dir": cache_dir})()
        self._retriever = type("Retriever", (), {"close": lambda _self: None})() if index_active else None
        self.refresh_calls = 0
        self.refresh_outcome = refresh_outcome
        self.bad_hash = bad_hash
        self.index_active = index_active
        self.fts_probe_hits = fts_probe_hits
        self.restore_calls = 0
        self.records = []
        for index, ptype, wtype in ((1, "quran", "quran"), (2, "hadith", "hadith")):
            passage_id = f"00000000-0000-0000-0000-{index:012d}"
            edition_id = "00000000-0000-0000-0000-000000000010"
            text = f"private fixture text {index}"
            digest = "0" * 64 if bad_hash else hashlib.sha256(text.encode("utf-8")).hexdigest()
            quran_meta = ({"passage_id": passage_id, "source_edition_id": edition_id, "passage_type": "quran"}
                          if ptype == "quran" else None)
            hadith_meta = ({"passage_id": passage_id, "source_edition_id": edition_id, "passage_type": "hadith"}
                           if ptype == "hadith" else None)
            self.records.append({
                "passage": {"id": passage_id, "source_edition_id": edition_id, "passage_type": ptype,
                            "original_text": text, "content_sha256": digest},
                "edition": {"id": edition_id, "source_work_id": "00000000-0000-0000-0000-000000000020",
                            "rights_status": "approved", "review_status": "approved", "publication_status": "published"},
                "work": {"id": "00000000-0000-0000-0000-000000000020", "work_type": wtype},
                "quran_metadata": quran_meta, "hadith_metadata": hadith_meta,
            })
        cache_dir.mkdir(parents=True, exist_ok=True)
        payload = "".join(json.dumps(item, ensure_ascii=False, separators=(",", ":")) + "\n" for item in self.records).encode("utf-8")
        self.fingerprint = hashlib.sha256(payload).hexdigest()
        (cache_dir / f"corpus-{self.fingerprint}.jsonl").write_bytes(payload)
        (cache_dir / "active.json").write_text(json.dumps({
            "format_version": 1, "filename": f"corpus-{self.fingerprint}.jsonl", "sha256": self.fingerprint,
            "record_count": len(self.records), "eligibility": ["rights_status=approved", "review_status=approved", "publication_status=published"],
            "fts_probe_hits": self.fts_probe_hits,
        }), encoding="utf-8")

    async def refresh(self):
        self.refresh_calls += 1
        if self.refresh_outcome != "success":
            return RefreshReport("failed", 1, 1, 0.01, None, "synthetic_page_failure", rejected=0)
        return RefreshReport("success", len(self.records), 1, 0.01, self.fingerprint, rejected=0,
                             fts_probe_hits=self.fts_probe_hits)

    async def diagnostics(self):
        return CacheDiagnostics(self.index_active, 0, "2026-01-01T00:00:00+00:00", len(self.records),
                                self.fingerprint, "success", None, 1, len(self.records))

    async def restore_previous_cache(self):
        self.restore_calls += 1
        return True

@pytest.mark.parametrize("mode,expected_code,expected_marker", [
    ("success", 0, "FINAL result=PASS"),
    ("page_failure", 3, "refresh=FAIL"),
    ("hash_failure", 4, "manifest=FAIL"),
    ("fts_index_failure", 4, "FTS5 indexed_term_probe=FAIL"),
    ("probe_failure", 4, "manifest=FAIL"),
])
def test_full_verifier_reports_failure_without_false_success(tmp_path, monkeypatch, capsys, mode, expected_code, expected_marker):
    provider = _FullVerifierProvider(
        tmp_path,
        refresh_outcome="failed" if mode == "page_failure" else "success",
        bad_hash=mode == "hash_failure",
        index_active=mode != "fts_index_failure",
        fts_probe_hits=0 if mode == "probe_failure" else 1,
    )
    monkeypatch.setattr(full_verifier, "load_dotenv", lambda *_args, **_kwargs: None)
    monkeypatch.setattr(full_verifier, "create_cloud_retrieval_provider", lambda _root: provider)
    monkeypatch.setenv("SUPABASE_URL", "https://lscfoklywbsypngrjkkn.supabase.co")
    monkeypatch.setenv("SUPABASE_SECRET_KEY", "test-secret-never-print")
    monkeypatch.setattr(sys, "argv", ["verify_cloud_retrieval_readonly", "--full"])

    code = full_verifier.main()
    output = capsys.readouterr().out
    assert code == expected_code
    assert expected_marker in output
    assert "test-secret-never-print" not in output
    assert "private fixture text" not in output
    assert "FINAL result=PASS" in output if mode == "success" else "FINAL result=PASS" not in output
    assert provider.refresh_calls == 1
    assert provider.restore_calls == (0 if mode in {"success", "page_failure"} else 1)


@pytest.mark.parametrize("field,value,error", [
    ("passage_id", "00000000-0000-0000-0000-000000000099", "passage mismatch"),
    ("source_edition_id", "00000000-0000-0000-0000-000000000099", "edition mismatch"),
    ("passage_type", "wrong_type", "passage type mismatch"),
])
@pytest.mark.parametrize("kind", ["quran", "hadith"])
def test_metadata_identity_and_type_mismatches_are_rejected(kind, field, value, error):
    row = _row("00000000-0000-0000-0000-000000000001")
    if kind == "quran":
        row["passage_type"] = "quran"
        row["hadith_metadata"] = None
        row["quran_passage_metadata"] = {
            "passage_id": row["id"], "source_edition_id": row["source_edition_id"],
            "passage_type": "quran", "surah_number": 1, "ayah_number": 1,
        }
        row["quran_passage_metadata"][field] = value
        surahs = {1: {"surah_number": 1, "name_arabic": "الفاتحة"}}
    else:
        row["hadith_metadata"][field] = value
        surahs = {}
    with pytest.raises(ValueError, match=error):
        normalize_cloud_passage(row, surahs)


def test_staging_and_incomplete_manifest_temps_are_cleaned_without_activating_them(tmp_path):
    provider = CloudKnowledgeRetrievalProvider(
        _settings(tmp_path), lambda: FakeRepository([_row("00000000-0000-0000-0000-000000000001")])
    )
    assert asyncio.run(provider.retrieve("token")).status == RetrievalStatus.SUCCESS
    active_before = (tmp_path / "active.json").read_bytes()
    stage = tmp_path / ".staging-interrupted.jsonl"
    partial_manifest = tmp_path / ".active.json.interrupted.tmp"
    stage.write_text('{"incomplete":', encoding="utf-8")
    partial_manifest.write_text('{"filename":', encoding="utf-8")

    restarted = CloudKnowledgeRetrievalProvider(
        _settings(tmp_path), lambda: (_ for _ in ()).throw(AssertionError("fresh active cache should be used"))
    )
    result = asyncio.run(restarted.retrieve("token"))
    assert result.status == RetrievalStatus.SUCCESS
    assert (tmp_path / "active.json").read_bytes() == active_before
    assert not stage.exists() and not partial_manifest.exists()


def test_valid_previous_manifest_survives_failed_refresh_after_active_manifest_corruption(tmp_path):
    current_text = "first corpus passage"
    rows = [_row("00000000-0000-0000-0000-000000000001", text=current_text)]
    provider = CloudKnowledgeRetrievalProvider(_settings(tmp_path), lambda: FakeRepository(rows))
    assert asyncio.run(provider.retrieve("first")).status == RetrievalStatus.SUCCESS

    rows[0] = _row("00000000-0000-0000-0000-000000000001", text="second corpus passage")
    assert asyncio.run(provider.refresh()).outcome == "success"
    assert (tmp_path / "previous.json").is_file()
    (tmp_path / "active.json").write_text('{"filename":', encoding="utf-8")

    offline = CloudKnowledgeRetrievalProvider(
        _settings(tmp_path), lambda: (_ for _ in ()).throw(RuntimeError("synthetic offline"))
    )
    failed = asyncio.run(offline.refresh())
    assert failed.outcome == "failed"
    result = asyncio.run(offline.retrieve("first"))
    assert result.status == RetrievalStatus.SUCCESS
    assert result.hits[0].original_text == current_text


def test_failed_manifest_activation_keeps_last_known_good_active_cache(tmp_path, monkeypatch):
    rows = [_row("00000000-0000-0000-0000-000000000001", text="known good cache")]
    provider = CloudKnowledgeRetrievalProvider(_settings(tmp_path), lambda: FakeRepository(rows))
    assert asyncio.run(provider.retrieve("known")).status == RetrievalStatus.SUCCESS
    active_before = (tmp_path / "active.json").read_bytes()
    rows[0] = _row("00000000-0000-0000-0000-000000000001", text="staged replacement")
    original_replace = cloud_provider_module.os.replace

    def fail_active_activation(source, destination):
        if Path(destination).name == "active.json":
            raise OSError("synthetic activation failure")
        original_replace(source, destination)

    monkeypatch.setattr(cloud_provider_module.os, "replace", fail_active_activation)
    report = asyncio.run(provider.refresh())
    assert report.outcome == "failed"
    assert (tmp_path / "active.json").read_bytes() == active_before
    result = asyncio.run(provider.retrieve("known"))
    assert result.status == RetrievalStatus.SUCCESS
    assert result.hits[0].original_text == "known good cache"


def test_final_corpus_is_reopened_and_validated_before_active_manifest_changes(tmp_path, monkeypatch):
    rows = [_row("00000000-0000-0000-0000-000000000001", text="known good cache")]
    provider = CloudKnowledgeRetrievalProvider(_settings(tmp_path), lambda: FakeRepository(rows))
    assert asyncio.run(provider.retrieve("known")).status == RetrievalStatus.SUCCESS
    active_before = (tmp_path / "active.json").read_bytes()
    rows[0] = _row("00000000-0000-0000-0000-000000000001", text="new validated candidate")
    original_validate = cloud_provider_module._validate_corpus_file
    validations = []

    def observe_final_validation(path, expected_hash, expected_count):
        validations.append(Path(path).name)
        assert (tmp_path / "active.json").read_bytes() == active_before
        original_validate(path, expected_hash, expected_count)

    monkeypatch.setattr(cloud_provider_module, "_validate_corpus_file", observe_final_validation)
    report = asyncio.run(provider.refresh())
    assert report.outcome == "success"
    assert any(name.startswith("corpus-") for name in validations)
    assert (tmp_path / "active.json").read_bytes() != active_before
    assert provider._retriever is not None
    assert provider._retriever.search("validated", top_k=1).hits[0].original_text == "new validated candidate"


@pytest.mark.parametrize("failure", ["corpus_write", "hash", "fts", "retriever", "manifest", "replace"])
def test_candidate_failures_preserve_previous_active_cache(tmp_path, monkeypatch, failure):
    rows = [_row("00000000-0000-0000-0000-000000000001", text="known good cache")]
    provider = CloudKnowledgeRetrievalProvider(_settings(tmp_path), lambda: FakeRepository(rows))
    assert asyncio.run(provider.retrieve("known")).status == RetrievalStatus.SUCCESS
    active_before = (tmp_path / "active.json").read_bytes()
    old_corpus = provider.active_cache_path
    rows[0] = _row("00000000-0000-0000-0000-000000000001", text="new candidate content")

    if failure == "corpus_write":
        monkeypatch.setattr(provider, "_write_staging_corpus", lambda *_: (_ for _ in ()).throw(OSError("write failure")))
    elif failure == "hash":
        original_validate = cloud_provider_module._validate_corpus_file

        def wrong_hash(path, expected_hash, expected_count):
            if Path(path).name.startswith(".staging-"):
                raise ValueError("synthetic digest mismatch")
            return original_validate(path, expected_hash, expected_count)

        monkeypatch.setattr(cloud_provider_module, "_validate_corpus_file", wrong_hash)
    elif failure == "fts":
        monkeypatch.setattr(LocalKnowledgeRetriever, "probe_indexed_term", lambda _self: 0)
    elif failure == "retriever":
        monkeypatch.setattr(cloud_provider_module, "LocalKnowledgeRetriever",
                            lambda *_args, **_kwargs: (_ for _ in ()).throw(sqlite3.OperationalError("fts unavailable")))
    elif failure == "manifest":
        monkeypatch.setattr(provider, "_write_json_candidate",
                            lambda *_: (_ for _ in ()).throw(OSError("manifest candidate failure")))
    elif failure == "replace":
        original_replace = cloud_provider_module.os.replace

        def fail_active(source, destination):
            if Path(destination).name == "active.json":
                raise OSError("active replace failed")
            original_replace(source, destination)

        monkeypatch.setattr(cloud_provider_module.os, "replace", fail_active)

    report = asyncio.run(provider.refresh())
    assert report.outcome == "failed"
    assert (tmp_path / "active.json").read_bytes() == active_before
    assert old_corpus is not None and old_corpus.is_file()
    assert provider._retriever is not None
    assert provider._retriever.search("known", top_k=1).hits[0].original_text == "known good cache"
    monkeypatch.undo()
    restarted = CloudKnowledgeRetrievalProvider(
        _settings(tmp_path), lambda: (_ for _ in ()).throw(AssertionError("validated active cache should load offline"))
    )
    assert asyncio.run(restarted.retrieve("known")).status == RetrievalStatus.SUCCESS
    assert restarted._retriever is not None
    assert restarted._retriever.search("known", top_k=1).hits[0].original_text == "known good cache"


def test_interruption_before_manifest_replace_keeps_previous_cache(tmp_path, monkeypatch):
    rows = [_row("00000000-0000-0000-0000-000000000001", text="before interruption")]
    provider = CloudKnowledgeRetrievalProvider(_settings(tmp_path), lambda: FakeRepository(rows))
    assert asyncio.run(provider.retrieve("before")).status == RetrievalStatus.SUCCESS
    active_before = (tmp_path / "active.json").read_bytes()
    rows[0] = _row("00000000-0000-0000-0000-000000000001", text="after candidate")
    original_replace = cloud_provider_module.os.replace

    def interrupt_before_active_replace(source, destination):
        if Path(destination).name == "active.json":
            raise KeyboardInterrupt("synthetic interruption before activate")
        original_replace(source, destination)

    monkeypatch.setattr(cloud_provider_module.os, "replace", interrupt_before_active_replace)
    with pytest.raises(KeyboardInterrupt):
        asyncio.run(provider.refresh())
    assert (tmp_path / "active.json").read_bytes() == active_before
    assert provider._retriever is not None
    assert provider._retriever.search("before", top_k=1).hits[0].original_text == "before interruption"
    restarted = CloudKnowledgeRetrievalProvider(
        _settings(tmp_path), lambda: (_ for _ in ()).throw(AssertionError("old cache should load offline"))
    )
    assert asyncio.run(restarted.retrieve("before")).status == RetrievalStatus.SUCCESS


def test_interruption_after_manifest_replace_atomically_restores_previous_cache(tmp_path, monkeypatch):
    rows = [_row("00000000-0000-0000-0000-000000000001", text="before interruption")]
    provider = CloudKnowledgeRetrievalProvider(_settings(tmp_path), lambda: FakeRepository(rows))
    assert asyncio.run(provider.retrieve("before")).status == RetrievalStatus.SUCCESS
    active_before = (tmp_path / "active.json").read_bytes()
    rows[0] = _row("00000000-0000-0000-0000-000000000001", text="after candidate")
    monkeypatch.setattr(provider, "_verify_active_manifest",
                        lambda *_: (_ for _ in ()).throw(KeyboardInterrupt("synthetic post-replace interruption")))
    with pytest.raises(KeyboardInterrupt):
        asyncio.run(provider.refresh())
    assert (tmp_path / "active.json").read_bytes() == active_before
    assert (tmp_path / "previous.json").is_file()
    assert provider._retriever is not None
    assert provider._retriever.search("before", top_k=1).hits[0].original_text == "before interruption"
    restarted = CloudKnowledgeRetrievalProvider(
        _settings(tmp_path), lambda: (_ for _ in ()).throw(AssertionError("restored cache should load offline"))
    )
    assert asyncio.run(restarted.retrieve("before")).status == RetrievalStatus.SUCCESS


def test_explicit_previous_cache_restore_revalidates_and_restores_old_generation(tmp_path):
    rows = [_row("00000000-0000-0000-0000-000000000001", text="first generation evidence")]
    provider = CloudKnowledgeRetrievalProvider(_settings(tmp_path), lambda: FakeRepository(rows))
    assert asyncio.run(provider.retrieve("first")).status == RetrievalStatus.SUCCESS
    first_manifest = (tmp_path / "active.json").read_bytes()
    rows[0] = _row("00000000-0000-0000-0000-000000000001", text="second generation evidence")
    assert asyncio.run(provider.refresh()).outcome == "success"
    assert (tmp_path / "active.json").read_bytes() != first_manifest
    assert asyncio.run(provider.restore_previous_cache()) is True
    assert (tmp_path / "active.json").read_bytes() == first_manifest
    assert provider._retriever is not None
    assert provider._retriever.search("first", top_k=1).hits[0].original_text == "first generation evidence"


def test_invalid_previous_cache_cannot_be_restored_and_active_is_unchanged(tmp_path):
    rows = [_row("00000000-0000-0000-0000-000000000001", text="active generation evidence")]
    provider = CloudKnowledgeRetrievalProvider(_settings(tmp_path), lambda: FakeRepository(rows))
    assert asyncio.run(provider.retrieve("active")).status == RetrievalStatus.SUCCESS
    active_before = (tmp_path / "active.json").read_bytes()
    (tmp_path / "previous.json").write_text("{invalid", encoding="utf-8")
    assert asyncio.run(provider.restore_previous_cache()) is False
    assert (tmp_path / "active.json").read_bytes() == active_before


@pytest.mark.parametrize("mutation", [
    "missing_refreshed_at", "invalid_refreshed_at", "naive_refreshed_at",
    "missing_fts_probe_hits", "zero_fts_probe_hits", "boolean_fts_probe_hits",
    "missing_page_size", "invalid_page_size", "boolean_version", "unknown_version",
    "filename_hash_mismatch", "extra_field",
])
def test_previous_manifest_contract_is_strict_and_rejection_preserves_active(tmp_path, mutation):
    rows = [_row("00000000-0000-0000-0000-000000000001", text="active cache remains searchable")]
    provider = CloudKnowledgeRetrievalProvider(_settings(tmp_path), lambda: FakeRepository(rows))
    assert asyncio.run(provider.retrieve("active")).status == RetrievalStatus.SUCCESS
    active_before = (tmp_path / "active.json").read_bytes()
    manifest = json.loads(active_before)
    if mutation == "missing_refreshed_at":
        manifest.pop("refreshed_at")
    elif mutation == "invalid_refreshed_at":
        manifest["refreshed_at"] = "not-a-timestamp"
    elif mutation == "naive_refreshed_at":
        manifest["refreshed_at"] = "2026-12-21T12:00:00"
    elif mutation == "missing_fts_probe_hits":
        manifest.pop("fts_probe_hits")
    elif mutation == "zero_fts_probe_hits":
        manifest["fts_probe_hits"] = 0
    elif mutation == "boolean_fts_probe_hits":
        manifest["fts_probe_hits"] = True
    elif mutation == "missing_page_size":
        manifest.pop("page_size")
    elif mutation == "invalid_page_size":
        manifest["page_size"] = 0
    elif mutation == "boolean_version":
        manifest["format_version"] = True
    elif mutation == "unknown_version":
        manifest["format_version"] = 2
    elif mutation == "filename_hash_mismatch":
        manifest["filename"] = "corpus-" + "0" * 64 + ".jsonl"
    elif mutation == "extra_field":
        manifest["unexpected"] = "not part of format version 1"
    (tmp_path / "previous.json").write_text(json.dumps(manifest), encoding="utf-8")

    assert asyncio.run(provider.restore_previous_cache()) is False
    assert (tmp_path / "active.json").read_bytes() == active_before
    assert provider._retriever is not None
    assert provider._retriever.search("active", top_k=1).hits[0].original_text == "active cache remains searchable"


def test_atomic_manifest_replace_on_windows_never_exposes_partial_or_missing_file(tmp_path):
    target = tmp_path / "active.json"
    first, second = b'{"generation":1}\n', b'{"generation":2}\n'
    target.write_bytes(first)
    provider = CloudKnowledgeRetrievalProvider(_settings(tmp_path), lambda: FakeRepository([]))
    observed = []
    stop = threading.Event()

    def reader():
        while not stop.is_set():
            try:
                observed.append(target.read_bytes())
            except FileNotFoundError:
                observed.append(b"MISSING")
            except PermissionError:
                # Windows may briefly deny a reader while another handle is
                # replacing the path; the next successful read must be complete.
                continue

    thread = threading.Thread(target=reader)
    thread.start()
    try:
        for index in range(100):
            provider._atomic_write_bytes("active.json", second if index % 2 else first)
    finally:
        stop.set()
        thread.join(timeout=2)
    assert observed
    assert set(observed) <= {first, second}


@pytest.mark.parametrize("crash_point,expected_active", [
    ("before", b'{"generation":1}\n'),
    ("after", b'{"generation":2}\n'),
])
def test_process_interruption_leaves_old_or_fully_published_manifest(tmp_path, crash_point, expected_active):
    import subprocess

    old = b'{"generation":1}\n'
    new = b'{"generation":2}\n'
    (tmp_path / "active.json").write_bytes(old)
    (tmp_path / "previous.json").write_bytes(old)
    stage = tmp_path / ".active.json.candidate"
    stage.write_bytes(new)
    code = (
        "import os,sys; from pathlib import Path; "
        "root=Path(sys.argv[1]); stage=root/'.active.json.candidate'; "
        "point=sys.argv[2]; "
        "os._exit(71) if point=='before' else None; "
        "os.replace(stage,root/'active.json'); os._exit(72)"
    )
    result = subprocess.run([sys.executable, "-c", code, str(tmp_path), crash_point], check=False)
    assert result.returncode == (71 if crash_point == "before" else 72)
    assert (tmp_path / "active.json").read_bytes() == expected_active
    assert (tmp_path / "previous.json").read_bytes() == old


@pytest.mark.parametrize("crash_point,expected_query", [
    ("after_final_corpus_validation", "old-marker"),
    ("after_manifest_candidate", "old-marker"),
    ("after_previous_manifest", "old-marker"),
    ("before_active_replace", "old-marker"),
    ("after_active_replace", "new-marker"),
])
def test_refresh_transaction_survives_hard_process_exit_at_publication_boundaries(
    tmp_path, crash_point, expected_query
):
    import os
    import subprocess

    cache_dir = tmp_path / "isolated-cache"
    old_text = "old generation old-marker evidence"
    initial = CloudKnowledgeRetrievalProvider(
        _settings(cache_dir), lambda: FakeRepository([_row("00000000-0000-0000-0000-000000000001", text=old_text)])
    )
    assert asyncio.run(initial.retrieve("old-marker")).status == RetrievalStatus.SUCCESS
    old_manifest = (cache_dir / "active.json").read_bytes()

    child_code = r'''
import os, runpy, sys
from pathlib import Path
from app.knowledge.retrieval import cloud_provider as module

root = Path(sys.argv[1])
point = sys.argv[2]
namespace = runpy.run_path(sys.argv[3])
provider_type = module.CloudKnowledgeRetrievalProvider
provider = provider_type(
    namespace["_settings"](root),
    lambda: namespace["FakeRepository"]([
        namespace["_row"]("00000000-0000-0000-0000-000000000001", text="new generation new-marker evidence")
    ]),
)

if point == "after_final_corpus_validation":
    original = module._validate_corpus_file
    calls = 0
    def stop_after_final(path, expected_hash, expected_count):
        global calls
        original(path, expected_hash, expected_count)
        calls += 1
        if calls == 2:
            os._exit(81)
    module._validate_corpus_file = stop_after_final
elif point == "after_manifest_candidate":
    original = provider._write_json_candidate
    def stop_after_candidate(name, payload):
        result = original(name, payload)
        if name == "active.json":
            os._exit(82)
        return result
    provider._write_json_candidate = stop_after_candidate
elif point == "after_previous_manifest":
    original = provider._atomic_write_bytes
    def stop_after_previous(name, payload):
        original(name, payload)
        if name == "previous.json":
            os._exit(83)
    provider._atomic_write_bytes = stop_after_previous
elif point in {"before_active_replace", "after_active_replace"}:
    original = provider._replace_file
    def stop_around_replace(source, destination):
        if Path(destination).name == "active.json" and point == "before_active_replace":
            os._exit(84)
        original(source, destination)
        if Path(destination).name == "active.json" and point == "after_active_replace":
            os._exit(85)
    provider._replace_file = stop_around_replace
else:
    raise RuntimeError("unknown crash point")

import asyncio
asyncio.run(provider.refresh())
os._exit(86)
'''
    process = subprocess.run(
        [sys.executable, "-c", child_code, str(cache_dir), crash_point, str(Path(__file__).resolve())],
        cwd=Path(__file__).resolve().parents[1], capture_output=True, timeout=30, check=False,
    )
    expected_exit_code = {
        "after_final_corpus_validation": 81,
        "after_manifest_candidate": 82,
        "after_previous_manifest": 83,
        "before_active_replace": 84,
        "after_active_replace": 85,
    }[crash_point]
    assert process.returncode == expected_exit_code

    # A fresh provider/process startup validates whichever complete Manifest
    # survived, then retrieves against that exact cache without any repository.
    inspector_code = r'''
import asyncio, runpy, sys
from pathlib import Path
namespace = runpy.run_path(sys.argv[1])
root = Path(sys.argv[2])
query = sys.argv[3]
provider = namespace["CloudKnowledgeRetrievalProvider"](
    namespace["_settings"](root), lambda: (_ for _ in ()).throw(AssertionError("unexpected repository use"))
)
async def inspect():
    result = await provider.retrieve(query)
    if result.status.value != "success" or not result.hits:
        raise SystemExit(91)
    expected_marker = "old-marker" if query == "old-marker" else "new-marker"
    if expected_marker not in result.hits[0].original_text:
        raise SystemExit(92)
    await provider.aclose()
asyncio.run(inspect())
'''
    inspected = subprocess.run(
        [sys.executable, "-c", inspector_code, str(Path(__file__).resolve()), str(cache_dir), expected_query],
        cwd=Path(__file__).resolve().parents[1], capture_output=True, timeout=30, check=False,
    )
    assert inspected.returncode == 0, inspected.stderr.decode("utf-8", errors="replace")
    active_after = (cache_dir / "active.json").read_bytes()
    if expected_query == "old-marker":
        assert active_after == old_manifest
    else:
        assert active_after != old_manifest
        previous = json.loads((cache_dir / "previous.json").read_text(encoding="utf-8"))
        assert (cache_dir / previous["filename"]).is_file()


def test_cancelled_refresh_holds_serialization_until_worker_finishes(tmp_path):
    worker_entered = threading.Event()
    release_worker = threading.Event()
    factory_calls = 0
    active_repositories = 0
    max_active_repositories = 0

    class BlockingRepository(FakeRepository):
        def read_page(self, resource, *, params, exact_count=False):
            if resource == "quran_surahs" and not worker_entered.is_set():
                worker_entered.set()
                if not release_worker.wait(timeout=5):
                    raise RuntimeError("test worker was not released")
            return super().read_page(resource, params=params, exact_count=exact_count)

        def close(self):
            nonlocal active_repositories
            active_repositories -= 1
            super().close()

    def factory():
        nonlocal factory_calls, active_repositories, max_active_repositories
        factory_calls += 1
        active_repositories += 1
        max_active_repositories = max(max_active_repositories, active_repositories)
        return BlockingRepository([_row("00000000-0000-0000-0000-000000000001")])

    provider = CloudKnowledgeRetrievalProvider(_settings(tmp_path), factory)

    async def scenario():
        first = asyncio.create_task(provider.refresh())
        entered = await asyncio.to_thread(worker_entered.wait, 2)
        assert entered
        first.cancel()
        second = asyncio.create_task(provider.refresh())
        await asyncio.sleep(0)
        # The second coroutine is waiting on the provider lock; its worker/factory
        # must not enter while the first synchronous worker is still blocked.
        assert factory_calls == 1
        assert active_repositories == 1
        release_worker.set()
        with pytest.raises(asyncio.CancelledError):
            await first
        second_report = await second
        assert second_report.outcome == "success"

    asyncio.run(scenario())
    assert max_active_repositories == 1
    result = asyncio.run(provider.retrieve("token"))
    assert result.status == RetrievalStatus.SUCCESS
    assert provider.active_cache_path and provider.active_cache_path.is_file()


def test_cache_startup_cleanup_waits_until_another_instance_finishes_using_stage(tmp_path):
    worker_entered = threading.Event()
    release_worker = threading.Event()
    second_load_started = threading.Event()

    class BlockingRepository(FakeRepository):
        def read_page(self, resource, *, params, exact_count=False):
            if resource == "quran_surahs" and not worker_entered.is_set():
                worker_entered.set()
                if not release_worker.wait(timeout=5):
                    raise RuntimeError("test worker was not released")
            return super().read_page(resource, params=params, exact_count=exact_count)

    first_provider = CloudKnowledgeRetrievalProvider(
        _settings(tmp_path),
        lambda: BlockingRepository([_row("00000000-0000-0000-0000-000000000001")]),
    )

    class ObservingProvider(CloudKnowledgeRetrievalProvider):
        def _load_cache_sync(self):
            second_load_started.set()
            return super()._load_cache_sync()

    second_provider = ObservingProvider(
        _settings(tmp_path), lambda: (_ for _ in ()).throw(AssertionError("fresh cache expected"))
    )

    async def scenario():
        first = asyncio.create_task(first_provider.refresh())
        assert await asyncio.to_thread(worker_entered.wait, 2)
        active_stage_files = list(tmp_path.glob(".staging-*.jsonl"))
        assert len(active_stage_files) == 1

        second_diagnostics = asyncio.create_task(second_provider.diagnostics())
        assert await asyncio.to_thread(second_load_started.wait, 2)
        # Startup cleanup has reached the process-level cache lock and must wait;
        # the first refresh's currently open stage remains untouched.
        assert active_stage_files[0].exists()
        release_worker.set()
        assert (await first).outcome == "success"
        assert (await second_diagnostics).active
        assert not active_stage_files[0].exists()  # atomically promoted by first refresh

    asyncio.run(scenario())


def test_incomplete_relationship_is_explicit_error():
    row = _row("00000000-0000-0000-0000-000000000001")
    row["source_editions"]["source_works"] = None
    with pytest.raises(ValueError, match="source_works relation"):
        from app.knowledge.retrieval.cloud_provider import normalize_cloud_passage
        normalize_cloud_passage(row, {})


def test_first_cache_create_and_fresh_cache_reuse(tmp_path):
    made = []
    rows = [_row("00000000-0000-0000-0000-000000000001")]
    def factory():
        repo = FakeRepository(rows)
        made.append(repo)
        return repo
    provider = CloudKnowledgeRetrievalProvider(_settings(tmp_path), factory)
    result = asyncio.run(provider.retrieve("token"))
    assert result.status == RetrievalStatus.SUCCESS
    assert result.hits[0].original_text == rows[0]["original_text"]
    assert result.hits[0].taxonomies[0]["label"] == "الإيمان"
    assert (tmp_path / "active.json").is_file()
    assert provider.active_cache_path and provider.active_cache_path.is_file()
    assert len(made) == 1
    asyncio.run(provider.retrieve("token"))
    assert len(made) == 1


def test_result_limit_and_no_results_are_distinct(tmp_path):
    rows = [_row(f"00000000-0000-0000-0000-{i:012d}", text=f"token text {i}") for i in range(1, 5)]
    provider = CloudKnowledgeRetrievalProvider(_settings(tmp_path), lambda: FakeRepository(rows))
    limited = asyncio.run(provider.retrieve("token", RetrievalOptions(top_k=2)))
    none = asyncio.run(provider.retrieve("zzzznotfound", RetrievalOptions(top_k=2)))
    assert len(limited.hits) == 2
    assert limited.candidate_count == 4
    assert none.status == RetrievalStatus.NO_RESULTS
    assert none.candidate_count == 0


def test_cache_refreshes_once_when_provider_session_starts(tmp_path):
    rows = [_row("00000000-0000-0000-0000-000000000001")]
    made = []
    def factory():
        made.append(1)
        return FakeRepository(rows)
    provider = CloudKnowledgeRetrievalProvider(_settings(tmp_path, page=2), factory)
    assert asyncio.run(provider.retrieve("token")).status == RetrievalStatus.SUCCESS
    active_before = json.loads((tmp_path / "active.json").read_text(encoding="utf-8"))
    provider._manifest["refreshed_at"] = "2000-01-01T00:00:00+00:00"
    result = asyncio.run(provider.retrieve("token"))
    assert result.status == RetrievalStatus.SUCCESS
    assert result.refresh_outcome == "success"
    assert len(made) == 1
    assert json.loads((tmp_path / "active.json").read_text(encoding="utf-8"))["refreshed_at"] == active_before["refreshed_at"]


def test_verified_cache_is_reused_without_cloud_refresh_after_provider_restart(tmp_path):
    rows = [_row("00000000-0000-0000-0000-000000000001")]
    first = CloudKnowledgeRetrievalProvider(_settings(tmp_path), lambda: FakeRepository(rows))
    assert asyncio.run(first.retrieve("token")).status == RetrievalStatus.SUCCESS
    attempts = []
    restarted = CloudKnowledgeRetrievalProvider(
        _settings(tmp_path),
        lambda: (attempts.append(1) or (_ for _ in ()).throw(AssertionError("verified cache should be reused"))),
    )
    result = asyncio.run(restarted.retrieve("token"))
    assert result.status == RetrievalStatus.SUCCESS
    assert result.refresh_outcome == "success"
    assert attempts == []


def test_fastapi_cached_retrieval_assessment_and_grounded_generation_integration(tmp_path):
    passage_id = "00000000-0000-0000-0000-000000000001"
    seed = CloudKnowledgeRetrievalProvider(
        _settings(tmp_path), lambda: FakeRepository([_row(passage_id, text="token source evidence")])
    )
    assert asyncio.run(seed.refresh()).outcome == "success"
    cached_provider = CloudKnowledgeRetrievalProvider(_settings(tmp_path), lambda: FakeRepository([_row(passage_id, text="token source evidence")]))

    class MultiResponseModels:
        def __init__(self):
            self.responses = [
                '{"intent":"request_explanation","topic":"token","sub_questions":[],"ambiguities":[],'
                '"needs_clarification":false,"clarification_question":null,"search_queries":["token"]}',
                '{"status":"sufficient","accepted_evidence_ids":["' + passage_id + '"]}',
                '{"segments":[{"type":"paragraph","text":"Evidence-based response.",'
                '"evidence_ids":["' + passage_id + '"]}],"needs_clarification":false}',
                    '{"segments":[{"segment_index":0,"supported":true}]}',
            ]
            self.calls = []

        async def generate_content(self, **kwargs):
            self.calls.append(kwargs)
            return SimpleNamespace(text=self.responses.pop(0), candidates=[], prompt_feedback=None)

    models = MultiResponseModels()
    gemini = GeminiProvider(api_key="test-key", model="test-model", client=SimpleNamespace(models=models))
    with TestClient(create_app(provider=gemini, retrieval_provider=cached_provider)) as client:
        response = client.post("/v1/assistant/answer", json={"question": "token?"})
    assert response.status_code == 200
    body = response.json()
    assert body["retrievalStatus"] == "sufficient", body
    assert body["segments"][0]["evidenceIds"] == [passage_id]
    assert body["references"][0]["sourceId"] == passage_id
    assert body["references"][0]["sourceWorkId"] == "00000000-0000-0000-0000-000000000020"
    assert body["references"][0]["sourceEditionId"] == "00000000-0000-0000-0000-000000000010"
    assert len(models.calls) == 4
    assert "question" in models.calls[0]["contents"]
    assert '"question": "token?"' in models.calls[1]["contents"]
    assert '"question": "token?"' in models.calls[2]["contents"]
    assert "token source evidence" in models.calls[2]["contents"]
    assert "Verify support for each generated answer segment" in models.calls[3]["config"]["system_instruction"]
    assert "token source evidence" in models.calls[3]["contents"]


def test_cloud_provider_uses_search_understood_text_and_keeps_raw_query(tmp_path):
    from app.knowledge.query_understanding import QueryUnderstandingResult, QuestionIntent

    passage_id = "00000000-0000-0000-0000-000000000001"
    seed = CloudKnowledgeRetrievalProvider(
        _settings(tmp_path), lambda: FakeRepository([_row(passage_id, text="token source evidence")])
    )
    assert asyncio.run(seed.refresh()).outcome == "success"
    cached_provider = CloudKnowledgeRetrievalProvider(_settings(tmp_path), lambda: FakeRepository([_row(passage_id, text="token source evidence")]))
    understood = QueryUnderstandingResult(
        original_text="النص الأصلي المختلف", search_text="token", tokens=("token",),
        intent=QuestionIntent.REQUEST_EXPLANATION, topic="token", sub_questions=(), ambiguities=(),
        needs_clarification=False, clarification_question=None, search_queries=("ignored query",),
        semantic_status="semantic_success",
    )
    result = asyncio.run(cached_provider.retrieve(understood, RetrievalOptions(top_k=8)))
    assert result.query == "النص الأصلي المختلف"
    assert result.status is RetrievalStatus.SUCCESS
    assert [hit.passage_id for hit in result.hits] == [passage_id]


def test_cloud_retrieve_many_reads_one_cache_generation_for_all_queries(tmp_path, monkeypatch):
    from app.knowledge.query_understanding import UnderstoodQuestion

    passage_id = "00000000-0000-0000-0000-000000000001"
    seed = CloudKnowledgeRetrievalProvider(
        _settings(tmp_path), lambda: FakeRepository([_row(passage_id, text="token evidence")])
    )
    assert asyncio.run(seed.refresh()).outcome == "success"
    provider = CloudKnowledgeRetrievalProvider(_settings(tmp_path), lambda: FakeRepository([_row(passage_id, text="token evidence")]))
    load_count = 0
    original_load = provider._load_cache_sync

    def counted_load():
        nonlocal load_count
        load_count += 1
        return original_load()

    monkeypatch.setattr(provider, "_load_cache_sync", counted_load)
    queries = (
        UnderstoodQuestion("raw user question", "token", ("token",)),
        UnderstoodQuestion("raw user question", "evidence", ("evidence",)),
    )
    results = asyncio.run(provider.retrieve_many(queries, RetrievalOptions(top_k=8)))
    assert load_count == 1
    assert [result.query for result in results] == ["raw user question", "raw user question"]
    assert all(result.status is RetrievalStatus.SUCCESS for result in results)
    assert all(result.hits[0].passage_id == passage_id for result in results)


@pytest.mark.parametrize("corruption", ["edition_identity", "hadith_identity", "eligibility", "content_hash"])
def test_restart_rejects_cache_with_invalid_source_relationships_or_integrity(tmp_path, corruption):
    rows = [_row("00000000-0000-0000-0000-000000000001")]
    seed = CloudKnowledgeRetrievalProvider(_settings(tmp_path), lambda: FakeRepository(rows))
    assert asyncio.run(seed.refresh()).outcome == "success"
    manifest_path = tmp_path / "active.json"
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    corpus_path = tmp_path / manifest["filename"]
    record = json.loads(corpus_path.read_text(encoding="utf-8"))
    if corruption == "edition_identity":
        record["edition"]["id"] = "different-edition"
    elif corruption == "hadith_identity":
        record["hadith_metadata"]["source_edition_id"] = "different-edition"
    elif corruption == "eligibility":
        record["edition"]["publication_status"] = "draft"
    else:
        record["passage"]["content_sha256"] = "0" * 64
    payload = (json.dumps(record, ensure_ascii=False, separators=(",", ":")) + "\n").encode("utf-8")
    digest = hashlib.sha256(payload).hexdigest()
    corrupted_path = tmp_path / f"corpus-{digest}.jsonl"
    corrupted_path.write_bytes(payload)
    manifest["filename"] = corrupted_path.name
    manifest["sha256"] = digest
    manifest_path.write_text(json.dumps(manifest), encoding="utf-8")

    restarted = CloudKnowledgeRetrievalProvider(
        _settings(tmp_path), lambda: (_ for _ in ()).throw(RuntimeError("offline"))
    )
    diagnostics = asyncio.run(restarted.diagnostics())
    assert diagnostics.active is False
    result = asyncio.run(restarted.retrieve("token"))
    assert result.status is RetrievalStatus.CACHE_ERROR
    assert result.hits == ()


def test_failed_refresh_keeps_last_good_cache_and_verified_cache_still_serves(tmp_path):
    rows = [_row("00000000-0000-0000-0000-000000000001")]
    provider = CloudKnowledgeRetrievalProvider(_settings(tmp_path), lambda: FakeRepository(rows))
    async def scenario():
        assert (await provider.retrieve("token")).status == RetrievalStatus.SUCCESS
        active_before = (tmp_path / "active.json").read_bytes()
        report = await provider.refresh()
        assert report.outcome == "success"
        assert (tmp_path / "active.json").read_bytes() != active_before
        failing = CloudKnowledgeRetrievalProvider(_settings(tmp_path), lambda: (_ for _ in ()).throw(RuntimeError("synthetic unavailable")))
        manifest_before = (tmp_path / "active.json").read_bytes()
        failed = await failing.refresh()
        assert failed.outcome == "failed"
        assert (tmp_path / "active.json").read_bytes() == manifest_before
        assert (await failing.retrieve("token")).status == RetrievalStatus.SUCCESS
    asyncio.run(scenario())


def test_verified_cache_is_served_without_automatic_refresh_or_ttl(tmp_path):
    rows = [_row("00000000-0000-0000-0000-000000000001")]

    async def scenario():
        provider = CloudKnowledgeRetrievalProvider(_settings(tmp_path), lambda: FakeRepository(rows))
        assert (await provider.retrieve("token")).status == RetrievalStatus.SUCCESS
        active = json.loads((tmp_path / "active.json").read_text(encoding="utf-8"))
        active["refreshed_at"] = "2000-01-01T00:00:00+00:00"
        (tmp_path / "active.json").write_text(json.dumps(active), encoding="utf-8")
        attempts = []

        def forbidden_cloud_access():
            attempts.append(1)
            raise AssertionError("verified cache should not be refreshed")

        session = CloudKnowledgeRetrievalProvider(_settings(tmp_path), forbidden_cloud_access)
        first = await session.retrieve("token")
        second = await session.retrieve("another token")
        assert first.status == second.status == RetrievalStatus.SUCCESS
        assert first.hits and second.hits
        assert first.refresh_outcome == second.refresh_outcome == "success"
        assert attempts == []
        assert (tmp_path / "active.json").exists()

    asyncio.run(scenario())


def test_partial_download_does_not_publish_stage_or_replace_active(tmp_path):
    rows = [_row("00000000-0000-0000-0000-000000000001")]
    good = CloudKnowledgeRetrievalProvider(_settings(tmp_path), lambda: FakeRepository(rows))
    assert asyncio.run(good.retrieve("token")).status == RetrievalStatus.SUCCESS
    manifest_before = (tmp_path / "active.json").read_bytes()
    class PartialReaderRepo(FakeRepository):
        def read_page(self, resource, *, params, exact_count=False):
            if resource == "source_passages" and not exact_count and self.calls:
                raise RuntimeError("network error")
            return super().read_page(resource, params=params, exact_count=exact_count)
    bad = CloudKnowledgeRetrievalProvider(_settings(tmp_path), lambda: PartialReaderRepo(rows))
    report = asyncio.run(bad.refresh())
    assert report.outcome == "failed"
    assert (tmp_path / "active.json").read_bytes() == manifest_before
    assert not list(tmp_path.glob(".staging-*.jsonl"))


def test_concurrent_refreshes_are_serialized(tmp_path):
    class SlowRepo(FakeRepository):
        active = 0
        maximum = 0
        def read_page(self, resource, *, params, exact_count=False):
            type(self).active += 1
            type(self).maximum = max(type(self).maximum, type(self).active)
            time.sleep(0.002)
            try:
                return super().read_page(resource, params=params, exact_count=exact_count)
            finally:
                type(self).active -= 1
    provider = CloudKnowledgeRetrievalProvider(_settings(tmp_path), lambda: SlowRepo([_row("00000000-0000-0000-0000-000000000001")]))
    async def run():
        return await asyncio.gather(provider.refresh(), provider.refresh())
    reports = asyncio.run(run())
    assert [report.outcome for report in reports] == ["success", "success"]
    assert SlowRepo.maximum == 1


def test_logs_do_not_include_secret_or_passage_text(tmp_path, caplog):
    secret = "cloud-key-never-log-this"
    text = "token confidential passage text not for logs"
    provider = CloudKnowledgeRetrievalProvider(
        CloudRetrievalSettings("https://example.supabase.co", secret, tmp_path),
        lambda: FakeRepository([_row("00000000-0000-0000-0000-000000000001", text=text)]),
    )
    with caplog.at_level(logging.INFO):
        result = asyncio.run(provider.retrieve("token"))
    assert result.status == RetrievalStatus.SUCCESS
    assert secret not in caplog.text
    assert text not in caplog.text
