"""Deliberately refresh the verified local retrieval cache from Supabase."""

from __future__ import annotations

import asyncio
import json
from pathlib import Path

from dotenv import load_dotenv

from app.knowledge.retrieval.cloud_provider import create_cloud_retrieval_provider

BACKEND_ROOT = Path(__file__).resolve().parents[2]


async def _run() -> int:
    load_dotenv(BACKEND_ROOT / ".env", override=False)
    provider = create_cloud_retrieval_provider(BACKEND_ROOT)
    try:
        report = await provider.refresh()
        print(json.dumps({
            "outcome": report.outcome,
            "records": report.records,
            "pages": report.pages,
            "duration_seconds": round(report.duration_seconds, 3),
            "failure_category": report.failure_category,
        }, ensure_ascii=False))
        return 0 if report.outcome == "success" else 1
    finally:
        await provider.aclose()


if __name__ == "__main__":
    raise SystemExit(asyncio.run(_run()))
