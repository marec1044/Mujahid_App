"""Small helpers for keeping configured credentials out of diagnostics."""

from __future__ import annotations

import os
import re
from typing import Any


_AUTH_VALUE = re.compile(r"(?i)(\b(?:authorization|apikey)\b\s*[:=]\s*)(?:bearer\s+)?[^\s,;]+")
_BEARER = re.compile(r"(?i)\bbearer\s+[A-Za-z0-9._~+/-]+=*")
_JWT = re.compile(r"\beyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}\b")


def redact_sensitive_text(value: str) -> str:
    """Redact configured secret values and common credential formats."""
    safe = value
    candidates = (
        os.getenv("SUPABASE_SECRET_KEY", ""),
        os.getenv("SUPABASE_" + "SERVICE_ROLE_KEY", ""),
        os.getenv("SUPABASE_ANON_KEY", ""),
        os.getenv("GEMINI_API_KEY", ""),
        os.getenv("OPENAI_API_KEY", ""),
    )
    for secret in sorted((item for item in candidates if item), key=len, reverse=True):
        safe = safe.replace(secret, "[REDACTED]")
    safe = _AUTH_VALUE.sub(r"\1[REDACTED]", safe)
    safe = _BEARER.sub("Bearer [REDACTED]", safe)
    safe = _JWT.sub("[REDACTED_JWT]", safe)
    return safe


def safe_error_message(error: BaseException) -> str:
    """Return a sanitized exception message suitable for CLI/log output."""
    return redact_sensitive_text(str(error))


class SecretRedactionFilter:
    """Logging filter that removes credential values and exception details."""

    def filter(self, record: Any) -> bool:
        rendered = record.getMessage()
        record.msg = redact_sensitive_text(rendered)
        record.args = ()
        # A traceback can include raw request headers from third-party exceptions.
        record.exc_info = None
        record.exc_text = None
        return True
