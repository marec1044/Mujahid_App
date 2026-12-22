from __future__ import annotations

from app.infrastructure.secret_safety import safe_error_message

import argparse
import json
import os
from pathlib import Path
import sys
from urllib.parse import urlparse

from app.knowledge.ingestion.openiti_hadith_trio import BOOKS, load_local_book
from app.knowledge.ingestion.openiti_hadith_trio_repository import OpenITIHadithTrioRepository


BACKEND_ROOT = Path(__file__).resolve().parents[2]
DEFAULT_SOURCE_DIR = BACKEND_ROOT / "data" / "sources" / "hadith" / "openiti_trio"


def main(argv: list[str] | None = None) -> int:
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8")
    parser = argparse.ArgumentParser(description="Import the three pinned OpenITI hadith texts into existing knowledge tables.")
    parser.add_argument("--source-dir", type=Path, default=DEFAULT_SOURCE_DIR)
    parser.add_argument("--apply", action="store_true", help="Write source, edition, passage, hadith metadata, and run rows to Cloud.")
    args = parser.parse_args(argv)
    try:
        books = [load_local_book(definition, args.source_dir) for definition in BOOKS]
    except Exception as exc:
        print(f"Local source validation failed ({type(exc).__name__}): {safe_error_message(exc)}", file=sys.stderr)
        return 2

    if not args.apply:
        print(json.dumps({"mode": "dry_run", "database_contacted": False,
                          "books": [{"openiti_id": b.book.openiti_id, "passages": len(b.passages),
                                     "sha256": b.source_sha256} for b in books]}, ensure_ascii=False))
        return 0

    from dotenv import load_dotenv
    load_dotenv(BACKEND_ROOT / ".env")
    url = os.getenv("SUPABASE_URL", "")
    if not url or not urlparse(url).hostname:
        print("Import stopped: SUPABASE_URL is missing or invalid.", file=sys.stderr)
        return 3
    if not os.getenv("SUPABASE_SECRET_KEY", ""):
        print("Import stopped: SUPABASE_SECRET_KEY is unavailable.", file=sys.stderr)
        return 3

    repository = OpenITIHadithTrioRepository(
        supabase_url=url, secret_key=os.getenv("SUPABASE_SECRET_KEY", ""),
    )
    outcomes = []
    try:
        repository.preflight()
        for book in books:
            result = repository.import_book(book)
            readback = repository.verify_book(book, result)
            outcomes.append({**result, "cloud_readback": readback})
    except Exception as exc:
        print("Import stopped after a protected validation/write error; inspect any returned ingestion run before retry. "
              f"Completed books: {json.dumps(outcomes, ensure_ascii=False)}. Error: {type(exc).__name__}: {safe_error_message(exc)}",
              file=sys.stderr)
        return 4
    finally:
        repository.close()
    print(json.dumps({"mode": "apply", "books": outcomes,
                      "total_passages": sum(x["passages_seen"] for x in outcomes),
                      "database_contacted": True, "rag_started": False}, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
