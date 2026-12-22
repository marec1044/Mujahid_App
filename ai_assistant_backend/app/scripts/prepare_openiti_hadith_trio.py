from __future__ import annotations

import argparse
import json
from pathlib import Path
import sys

from app.knowledge.ingestion.openiti_hadith_trio import BOOKS, OpenITIHadithError, load_local_book, summarize


DEFAULT_SOURCE_DIR = Path(__file__).resolve().parents[2] / "data" / "sources" / "hadith" / "openiti_trio"


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Read-only validation and dry run for three pinned OpenITI hadith sources.")
    parser.add_argument("--source-dir", type=Path, default=DEFAULT_SOURCE_DIR)
    args = parser.parse_args(argv)
    reports = []
    failures = []
    for book in BOOKS:
        try:
            parsed = load_local_book(book, args.source_dir)
            reports.append(summarize(parsed))
        except (OSError, OpenITIHadithError) as exc:
            failures.append({"openiti_id": book.openiti_id, "error": str(exc)})
    print(json.dumps({"mode": "dry_run", "database_contacted": False, "books": reports, "failures": failures},
                     ensure_ascii=False, indent=2, sort_keys=True))
    return 0 if not failures else 2


if __name__ == "__main__":
    raise SystemExit(main())
