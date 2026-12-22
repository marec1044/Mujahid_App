from __future__ import annotations

import logging
from pathlib import Path
import re

import pytest

from app.infrastructure.secret_safety import SecretRedactionFilter, safe_error_message
from app.knowledge.ingestion.supabase_rest import SupabaseKnowledgeRepository, SupabaseImportError


def test_repository_requires_new_secret_key(monkeypatch):
    monkeypatch.delenv("SUPABASE_SECRET_KEY", raising=False)
    with pytest.raises(ValueError, match="SUPABASE_SECRET_KEY is required"):
        SupabaseKnowledgeRepository(supabase_url="https://example.supabase.co", secret_key="")


def test_repository_sends_secret_only_as_apikey_and_keeps_schema_profiles():
    repository = SupabaseKnowledgeRepository(
        supabase_url="https://example.supabase.co", secret_key="test-secret-value",
    )
    try:
        headers = repository._client.headers
        assert headers["apikey"] == "test-secret-value"
        assert "Authorization" not in headers
        assert headers["Accept-Profile"] == "knowledge"
        assert headers["Content-Profile"] == "knowledge"
    finally:
        repository.close()


def test_read_only_verifier_sends_secret_only_as_apikey():
    from app.knowledge.ingestion.verify_tanzil_quran import SupabaseReadOnlyRestClient

    class FakeClient:
        def close(self):
            pass

    client = SupabaseReadOnlyRestClient(
        supabase_url="https://example.supabase.co", secret_key="test-only-read-secret", http_client=FakeClient(),
    )
    try:
        assert client._headers == {
            "apikey": "test-only-read-secret",
            "Accept-Profile": "knowledge",
        }
    finally:
        client.close()


def test_repository_suppresses_secret_from_transport_exception_and_streams(monkeypatch, capsys):
    secret = "test-secret-in-exception"
    monkeypatch.setenv("SUPABASE_SECRET_KEY", secret)

    class RaisingClient:
        def request(self, *_args, **_kwargs):
            raise __import__("httpx").ConnectError(f"request failed with apikey={secret}")

        def close(self):
            pass

    repository = SupabaseKnowledgeRepository(
        supabase_url="https://example.supabase.co", secret_key=secret, client=RaisingClient(),
    )
    with pytest.raises(SupabaseImportError) as caught:
        repository._request("GET", "source_works")
    repository.close()
    print("request failed safely")
    captured = capsys.readouterr()
    diagnostic = str(caught.value) + captured.out + captured.err
    assert secret not in diagnostic
    assert "with apikey=" not in diagnostic


def test_exception_and_logging_diagnostics_redact_configured_credentials(monkeypatch, capsys):
    secret = "configured-secret-sentinel"
    monkeypatch.setenv("SUPABASE_SECRET_KEY", secret)
    assert secret not in safe_error_message(RuntimeError(f"failure: {secret}"))

    logger = logging.getLogger("secret-redaction-test")
    handler = logging.StreamHandler()
    handler.addFilter(SecretRedactionFilter())
    logger.addHandler(handler)
    try:
        logger.error("failure: %s", secret)
    finally:
        logger.removeHandler(handler)
        handler.close()
    output = capsys.readouterr()
    assert secret not in output.out + output.err
    assert "[REDACTED]" in output.err


def test_operational_code_does_not_reintroduce_legacy_key_or_bearer_secret():
    root = Path(__file__).resolve().parents[1]
    legacy_name = "SUPABASE_" + "SERVICE_ROLE_KEY"
    operational_roots = [root / "app", root.parent / "reports" / "rag_integration_audit" / "retrieval_benchmark"]
    operational_suffixes = {".py", ".ps1", ".sh", ".bat", ".cmd"}
    py_files = [path for base in operational_roots for path in base.rglob("*")
                if path.is_file() and path.suffix.lower() in operational_suffixes]
    violations = []
    for path in py_files:
        source = path.read_text(encoding="utf-8")
        if legacy_name in source:
            violations.append(f"legacy setting: {path.relative_to(root.parent)}")
        if "SUPABASE_SECRET_KEY" in source and re.search(
            r"Authorization\s*[:=].{0,80}(?:Bearer.{0,20})?(?:secret_key|SUPABASE_SECRET_KEY|\bKEY\b|\bkey\b|\bk\b)",
            source,
            re.IGNORECASE,
        ):
            violations.append(f"secret sent in Authorization: {path.relative_to(root.parent)}")
    docs = [root / ".env.example", root / "README.md"]
    for path in docs:
        if legacy_name in path.read_text(encoding="utf-8"):
            violations.append(f"legacy environment setting documented: {path.relative_to(root.parent)}")
    assert not violations, "\n".join(violations)
