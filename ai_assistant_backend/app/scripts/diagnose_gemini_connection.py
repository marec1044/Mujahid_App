"""Run exactly one safe Gemini semantic-analysis request and save diagnostics."""

from __future__ import annotations

import asyncio
import json
import os
import re
import socket
import sys
import time
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

from dotenv import load_dotenv

BACKEND_ROOT = Path(__file__).resolve().parents[2]
PROJECT_ROOT = BACKEND_ROOT.parent
sys.path.insert(0, str(BACKEND_ROOT))
load_dotenv(BACKEND_ROOT / ".env")

from app.domain.provider import (  # noqa: E402
    InvalidProviderResponseError,
    ProviderInternalError,
    ProviderRateLimitError,
    ProviderRequestRejectedError,
    ProviderTimeoutError,
    ProviderUnavailableError,
)
from app.infrastructure.gemini_provider import GeminiProvider  # noqa: E402
from app.knowledge.query_understanding import (  # noqa: E402
    QueryUnderstandingService,
    SemanticQuestionAnalysis,
    _ANALYSIS_SYSTEM_INSTRUCTION,
)
from app.main import build_provider_from_environment  # noqa: E402

OUTPUT_PATH = (
    PROJECT_ROOT
    / "reports"
    / "rag_integration_audit"
    / "retrieval_benchmark"
    / "gemini_connection_diagnostic.json"
)
TEST_QUESTION = "ما معنى الصبر؟"
_SECRET_VALUE = re.compile(r"(?i)(?:AIza[0-9A-Za-z_-]{20,}|Bearer\s+\S+)")
_SENSITIVE_PARAMETER = re.compile(
    r"(?i)(api[_-]?key|key|token|authorization)=([^&\s]+)"
)


def _sanitize_message(value: Any) -> str:
    text = str(value)
    text = _SECRET_VALUE.sub("[REDACTED]", text)
    text = _SENSITIVE_PARAMETER.sub(lambda match: f"{match.group(1)}=[REDACTED]", text)
    return re.sub(r"[\r\n\t]+", " ", text)[:500]


def _exception_chain(exc: BaseException) -> list[dict[str, str]]:
    chain: list[dict[str, str]] = []
    seen: set[int] = set()
    pending: list[BaseException] = [exc]
    while pending and len(chain) < 48:
        current = pending.pop(0)
        if id(current) in seen:
            continue
        seen.add(id(current))
        chain.append({
            "type": type(current).__name__,
            "message": _sanitize_message(current),
        })
        nested = getattr(current, "exceptions", None)
        if isinstance(nested, tuple):
            pending.extend(item for item in nested if isinstance(item, BaseException))
        linked = current.__cause__ or current.__context__
        if linked is not None:
            pending.append(linked)
    return chain


def _classify(exc: BaseException, chain: list[dict[str, str]]) -> tuple[str, str | None]:
    text = " ".join(item["message"].lower() for item in chain)
    if isinstance(exc, ProviderTimeoutError):
        return "timeout", None
    if isinstance(exc, ProviderRateLimitError):
        return "rate_limit", None
    if isinstance(exc, ProviderRequestRejectedError):
        if "401" in text or "403" in text or "unauth" in text:
            return "authentication", None
        return "provider_rejected_request", None
    if isinstance(exc, ProviderUnavailableError):
        if any(token in text for token in ("certificate_verify_failed", "ssl", "tls")):
            return "connect_error", "tls"
        if any(token in text for token in ("getaddrinfo", "name or service not known", "nodename")):
            return "connect_error", "dns"
        if any(token in text for token in ("refused", "network is unreachable", "no route to host")):
            return "connect_error", "socket_or_network_route"
        return "connect_error", "connection_phase_unresolved"
    if isinstance(exc, InvalidProviderResponseError):
        return "invalid_provider_response", None
    if isinstance(exc, ProviderInternalError):
        return "provider_error", None
    return "unexpected_error", None


async def _run_one() -> dict[str, Any]:
    provider_name = os.getenv("AI_PROVIDER", "mock").strip().lower()
    result: dict[str, Any] = {
        "run_at_utc": datetime.now(timezone.utc).isoformat(),
        "provider_configured": provider_name,
        "api_key_configured": bool(os.getenv("GEMINI_API_KEY", "").strip()),
        "question": TEST_QUESTION,
        "request_count": 0,
        "status": "not_run",
    }
    if provider_name != "gemini" or not result["api_key_configured"]:
        result["status"] = "not_run_gemini_not_configured"
        return result

    provider = build_provider_from_environment()
    if not isinstance(provider, GeminiProvider):
        result["status"] = "not_run_configured_provider_is_not_gemini"
        return result

    started = time.perf_counter()
    result["request_count"] = 1
    try:
        raw = await provider.analyze_question_json(
            system_instruction=_ANALYSIS_SYSTEM_INSTRUCTION,
            contents=json.dumps({"question": TEST_QUESTION}, ensure_ascii=False),
            response_schema=SemanticQuestionAnalysis.model_json_schema(),
        )
        analysis = SemanticQuestionAnalysis.model_validate(
            QueryUnderstandingService._parse_one_json_object(raw.text)
        )
        result.update({
            "status": "success",
            "latency_ms": round((time.perf_counter() - started) * 1000, 2),
            "validated_analysis": analysis.model_dump(mode="json"),
            "token_usage": raw.token_usage.model_dump() if raw.token_usage else None,
            "json_valid": True,
            "pydantic_valid": True,
        })
    except Exception as exc:
        chain = _exception_chain(exc)
        category, connection_stage = _classify(exc, chain)
        result.update({
            "status": "failure",
            "latency_ms": round((time.perf_counter() - started) * 1000, 2),
            "error_category": category,
            "connection_stage": connection_stage,
            "exception_chain": chain,
            "json_valid": False,
            "pydantic_valid": False,
        })
    finally:
        close = getattr(provider, "aclose", None)
        if close is not None:
            await close()
    return result


def main() -> int:
    dns: dict[str, Any]
    try:
        addresses = socket.getaddrinfo(
            "generativelanguage.googleapis.com", 443, type=socket.SOCK_STREAM
        )
        dns = {"status": "success", "address_count": len(addresses)}
    except Exception as exc:
        dns = {"status": "failure", "exception_type": type(exc).__name__}

    result = asyncio.run(_run_one())
    result["dns"] = dns
    OUTPUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    OUTPUT_PATH.write_text(json.dumps(result, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    summary = {key: value for key, value in result.items() if key != "validated_analysis"}
    if result.get("validated_analysis"):
        summary["intent"] = result["validated_analysis"]["intent"]
        summary["topic"] = result["validated_analysis"]["topic"]
    summary["output_file"] = str(OUTPUT_PATH.relative_to(PROJECT_ROOT))
    print(json.dumps(summary, ensure_ascii=False, indent=2))
    return 0 if result["status"] in {"success", "failure"} else 2


if __name__ == "__main__":
    raise SystemExit(main())
