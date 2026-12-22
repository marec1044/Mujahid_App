from __future__ import annotations

from app.infrastructure.secret_safety import safe_error_message

import argparse
import os
import sys
from pathlib import Path

from dotenv import load_dotenv

from app.knowledge.ingestion.supabase_rest import SupabaseKnowledgeRepository
from app.knowledge.ingestion.tanzil_quran import (
    DEFAULT_SOURCE_PATH,
    EXPECTED_TOTAL_AYAHS,
    import_parsed_quran,
    parse_tanzil_file,
)

BACKEND_ROOT = Path(__file__).resolve().parents[2]


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description="Validate and optionally import the original Tanzil Uthmani Quran text."
    )
    parser.add_argument(
        "--apply",
        action="store_true",
        help="Write to Supabase. Without this flag the command only validates (dry run).",
    )
    return parser


def main(argv: list[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    source_path = BACKEND_ROOT / DEFAULT_SOURCE_PATH
    try:
        parsed = parse_tanzil_file(source_path)
        if not args.apply:
            summary = import_parsed_quran(parsed, dry_run=True)
            print(
                f"Dry run passed: {summary.verses_seen} ayahs validated; "
                f"source SHA-256 {summary.source_sha256}. Database was not contacted."
            )
            return 0

        load_dotenv(BACKEND_ROOT / ".env")
        supabase_url = os.getenv("SUPABASE_URL", "")
        secret_key = os.getenv("SUPABASE_SECRET_KEY", "")
        repository = SupabaseKnowledgeRepository(
            supabase_url=supabase_url,
            secret_key=secret_key,
        )
        try:
            summary = import_parsed_quran(parsed, repository=repository, dry_run=False)
        finally:
            repository.close()
    except (FileNotFoundError, ValueError, RuntimeError) as exc:
        print(f"Import not completed: {safe_error_message(exc)}", file=sys.stderr)
        return 2
    except Exception as exc:
        print(f"Import not completed ({type(exc).__name__}). Check the sanitized error above.", file=sys.stderr)
        return 2

    print(
        f"Import completed: {summary.verses_seen} ayahs seen; "
        f"{summary.verses_inserted} inserted, {summary.verses_updated} updated, "
        f"{summary.verses_skipped} unchanged; source SHA-256 {summary.source_sha256}."
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
