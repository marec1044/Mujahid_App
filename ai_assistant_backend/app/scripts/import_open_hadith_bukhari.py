from __future__ import annotations

from app.infrastructure.secret_safety import safe_error_message

import argparse
import os
from pathlib import Path
import sys

from app.knowledge.ingestion.open_hadith_bukhari import load_release_archive, summarize_source
from app.knowledge.ingestion.open_hadith_repository import OpenHadithRepository

BACKEND_ROOT = Path(__file__).resolve().parents[2]


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Validate Open Hadith Data v0.1.0 Bukhari release (dry-run unless --apply is explicit)."
    )
    parser.add_argument("--archive", required=True, type=Path,
                        help="Path to the official open-hadith-data-0.1.0.zip release archive.")
    parser.add_argument("--apply", action="store_true",
                        help="Explicitly write validated records to Supabase; requires separate project approval.")
    args = parser.parse_args(argv)
    try:
        source = load_release_archive(args.archive)
    except Exception as exc:
        print(f"Open Hadith Bukhari validation failed ({type(exc).__name__}): {safe_error_message(exc)}", file=sys.stderr)
        return 2

    summary = summarize_source(source)
    if not args.apply:
        print(
            "Dry run passed: "
            f"release=v{source.release_version}, records={summary['records']}, "
            f"unique_ids={summary['unique_ids']}, duplicate_number_groups={summary['duplicate_number_groups']}, "
            f"primary_number_range={summary['number_range'][0]}-{summary['number_range'][1]}, "
            f"distinct_primary_numbers={summary['distinct_primary_numbers']}, "
            f"gaps_in_primary_number_range={summary['missing_primary_numbers_in_range']}, "
            f"subnumber_records={summary['explicit_subnumber_records']}, "
            f"books={summary['books']}, book_bab_pairs={summary['distinct_book_bab_pairs']}, "
            f"unassigned_babs={summary['records_with_unassigned_bab']}, "
            f"isnad_and_matn={summary['isnad_and_matn']}, "
            f"exactly_one_split_field={summary['exactly_one_of_isnad_matn']}, "
            f"neither_split_field={summary['neither_isnad_nor_matn']}, "
            f"data_sha256={source.data_sha256}, manifest_sha256={source.manifest_sha256}, "
            f"archive_sha256={source.archive_sha256}. Database was not contacted."
        )
        return 0

    # Credentials are loaded only after explicit --apply; never display them.
    from dotenv import load_dotenv
    load_dotenv(BACKEND_ROOT / ".env")
    try:
        repository = OpenHadithRepository(
            supabase_url=os.getenv("SUPABASE_URL", ""),
            secret_key=os.getenv("SUPABASE_SECRET_KEY", ""),
        )
        try:
            result = repository.import_bukhari(source)
        finally:
            repository.close()
    except Exception as exc:
        print(f"Import not completed ({type(exc).__name__}): {safe_error_message(exc)}", file=sys.stderr)
        return 2
    print(
        f"Import completed: {result['seen']} seen; {result['inserted']} inserted, "
        f"{result['updated']} updated, {result['skipped']} unchanged."
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
