"""One-shot DNS/TCP/TLS/unauthenticated HTTPS diagnostics; never reads API keys."""

from __future__ import annotations

import json
import socket
import ssl
import sys
import time
import urllib.request
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

import httpx

PROJECT_ROOT = Path(__file__).resolve().parents[3]
OUTPUT = PROJECT_ROOT / "reports" / "rag_integration_audit" / "retrieval_benchmark" / "gemini_transport_diagnostic.json"
HOST = "generativelanguage.googleapis.com"
PORT = 443
TIMEOUT = 4.0


def _safe_exception(exc: BaseException) -> list[dict[str, str]]:
    rows: list[dict[str, str]] = []
    seen: set[int] = set()
    pending: list[BaseException] = [exc]
    while pending and len(rows) < 40:
        current = pending.pop(0)
        if id(current) in seen:
            continue
        seen.add(id(current))
        # Network exception messages can contain full URLs; omit message values
        # and retain only exception classes and OS errno for safe classification.
        row = {"type": type(current).__name__}
        errno = getattr(current, "errno", None)
        if isinstance(errno, int):
            row["errno"] = str(errno)
        rows.append(row)
        children = getattr(current, "exceptions", None)
        if isinstance(children, tuple):
            pending.extend(item for item in children if isinstance(item, BaseException))
        linked = current.__cause__ or current.__context__
        if linked is not None:
            pending.append(linked)
    return rows


def _time_call(action) -> dict[str, Any]:
    started = time.perf_counter()
    try:
        value = action()
        return {"status": "success", "duration_ms": round((time.perf_counter() - started) * 1000, 2), "value": value}
    except BaseException as exc:
        return {
            "status": "failure",
            "duration_ms": round((time.perf_counter() - started) * 1000, 2),
            "exception_chain": _safe_exception(exc),
        }


def main() -> int:
    result: dict[str, Any] = {
        "run_at_utc": datetime.now(timezone.utc).isoformat(),
        "python_executable": sys.executable,
        "python_version": sys.version.split()[0],
        "httpx_version": httpx.__version__,
        "target_host": HOST,
        "target_port": PORT,
        "per_test_timeout_seconds": TIMEOUT,
        "api_key_used": False,
        "attempts_per_test": 1,
    }
    try:
        addresses = socket.getaddrinfo(HOST, PORT, type=socket.SOCK_STREAM)
        unique = []
        seen = set()
        for family, socktype, proto, canonname, sockaddr in addresses:
            ip = sockaddr[0]
            if ip not in seen:
                seen.add(ip)
                unique.append({"family": "IPv6" if family == socket.AF_INET6 else "IPv4", "ip": ip})
        result["dns"] = {"status": "success", "addresses": unique}
    except BaseException as exc:
        result["dns"] = {"status": "failure", "exception_chain": _safe_exception(exc)}
        unique = []

    proxies = urllib.request.getproxies()
    result["proxy"] = {
        "urllib_proxy_schemes": sorted(proxies.keys()),
        "httpx_trust_env": True,
        "proxy_values_suppressed": True,
    }

    if unique:
        target_ip = unique[0]["ip"]

        def tcp_connect():
            with socket.create_connection((target_ip, PORT), timeout=TIMEOUT):
                return {"connected_ip": target_ip, "connected_port": PORT}

        result["tcp_direct"] = _time_call(tcp_connect)

        def tls_connect():
            context = ssl.create_default_context()
            with socket.create_connection((target_ip, PORT), timeout=TIMEOUT) as raw:
                with context.wrap_socket(raw, server_hostname=HOST) as secure:
                    return {
                        "connected_ip": target_ip,
                        "sni_hostname": HOST,
                        "tls_version": secure.version(),
                        "certificate_verified": True,
                    }

        result["tls_direct"] = _time_call(tls_connect)
    else:
        result["tcp_direct"] = {"status": "not_run_dns_failed"}
        result["tls_direct"] = {"status": "not_run_dns_failed"}

    def unauthenticated_http():
        with httpx.Client(timeout=TIMEOUT, trust_env=True, follow_redirects=False) as client:
            response = client.get(f"https://{HOST}/v1/models")
            return {"http_status": response.status_code, "api_key_sent": False}

    result["https_unauthenticated"] = _time_call(unauthenticated_http)
    if result["https_unauthenticated"].get("status") == "success":
        status = result["https_unauthenticated"]["value"]["http_status"]
        result["https_unauthenticated"]["classification"] = (
            "http_reached_auth_rejection_expected_without_key" if status in {401, 403}
            else "http_reached_no_key_status_returned"
        )

    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    OUTPUT.write_text(json.dumps(result, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(result | {"output_file": str(OUTPUT.relative_to(PROJECT_ROOT))}, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
