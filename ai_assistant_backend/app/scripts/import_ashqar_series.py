from __future__ import annotations

from app.infrastructure.secret_safety import safe_error_message

import argparse
import json
import os
from pathlib import Path
import sys

from app.knowledge.ingestion.ashqar_series import (
    DEFAULT_RIGHTS_BASIS,
    DEFAULT_SOURCE_DIR,
    AshqarSourceError,
    parse_series,
    summarize_source_book,
)
from app.knowledge.ingestion.ashqar_series_repository import (
    AshqarSeriesRepository,
    SupabaseImportError,
    load_rights_basis,
)


BACKEND_ROOT = Path(__file__).resolve().parents[2]


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description=("Validate the eight pinned Ketabonline JSON sources locally. Dry Run is the default; "
                     "--apply explicitly writes only source-work, edition, page-passage, and ingestion-run rows.")
    )
    parser.add_argument("--source-dir", type=Path, default=DEFAULT_SOURCE_DIR)
    parser.add_argument("--rights-basis", type=Path, default=DEFAULT_RIGHTS_BASIS)
    parser.add_argument("--apply", action="store_true", help="Import original source page HTML into existing knowledge tables.")
    return parser


def main(argv: list[str] | None = None) -> int:
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8")
    args = build_parser().parse_args(argv)
    try:
        books = parse_series(args.source_dir)
        rights = load_rights_basis(args.rights_basis)
    except (AshqarSourceError, SupabaseImportError, OSError) as exc:
        print(f"Validation failed ({type(exc).__name__}): {safe_error_message(exc)}", file=sys.stderr)
        return 2

    summaries = [summarize_source_book(book) for book in books]
    total_pages = sum(item["source_page_records"] for item in summaries)
    if not args.apply:
        print("Dry run passed: " + json.dumps({
            "books": summaries,
            "total_source_page_records": total_pages,
            "source_writes": 0,
            "cloud_contacted": False,
            "rag_started": False,
            "rights_status_for_project_scope": rights["rights_status_for_project_scope"],
            "review_status": "pending",
            "publication_status": "draft",
            "rag_release_status": rights["rag_release_status"],
        }, ensure_ascii=False, sort_keys=True))
        return 0

    # Secrets and the REST adapter are intentionally loaded only after the explicit --apply flag.
    from dotenv import load_dotenv
    load_dotenv(BACKEND_ROOT / ".env")
    supabase_url = os.getenv("SUPABASE_URL", "")
    try:
        repository = AshqarSeriesRepository(
            supabase_url=supabase_url,
            secret_key=os.getenv("SUPABASE_SECRET_KEY", ""),
            rights_basis=rights,
        )
        results = []
        try:
            for book in books:
                results.append(repository.import_book(book, rights))
        finally:
            repository.close()
    except Exception as exc:
        print(f"Import halted ({type(exc).__name__}); inspect ingestion_runs before retry.", file=sys.stderr)
        return 4
    print("Import completed: " + json.dumps({"books": results}, ensure_ascii=False, sort_keys=True))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
