from __future__ import annotations

from app.infrastructure.secret_safety import safe_error_message

import argparse
import os
from pathlib import Path
import sys

from app.knowledge.ingestion.open_hadith_muslim import load_release_archive, summarize_source


BACKEND_ROOT = Path(__file__).resolve().parents[2]


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description=(
            "Validate Open Hadith Data v0.1.0 Sahih Muslim release "
            "(dry-run unless --apply is explicitly supplied)."
        )
    )
    parser.add_argument("--archive", required=True, type=Path,
                        help="Path to the official open-hadith-data-0.1.0.zip release archive.")
    parser.add_argument("--apply", action="store_true",
                        help="Explicitly write the validated Muslim edition to Supabase.")
    args = parser.parse_args(argv)
    try:
        source = load_release_archive(args.archive)
    except Exception as exc:
        print(f"Open Hadith Muslim validation failed ({type(exc).__name__}): {safe_error_message(exc)}", file=sys.stderr)
        return 2

    summary = summarize_source(source)
    if not args.apply:
        print(
            "Dry run passed: "
            f"release=v{source.release_version}, records={summary['records']}, "
            f"valid_json_records={summary['records']}, invalid_json=0, duplicate_ids=0, "
            f"duplicate_passage_keys={summary['duplicate_passage_keys']}, "
            f"unique_ids={summary['unique_ids']}, unnumbered={summary['unnumbered']}, "
            f"explicitly_unnumbered={summary['explicitly_unnumbered']}, "
            f"duplicate_number_groups_within_book={summary['duplicate_number_groups_within_book']}, "
            f"number_sub_field_records={summary['number_sub_field_records']}, "
            f"abd_al_baqi_records={summary['abd_al_baqi_records']}, "
            f"abd_al_baqi_unique_numbers={summary['abd_al_baqi_unique_numbers']}, "
            f"abd_al_baqi_gaps={len(summary['abd_al_baqi_gaps_in_observed_range'])}, "
            f"books={summary['books']}, book_bab_pairs={summary['book_bab_pairs']}, "
            f"unassigned_babs={summary['unassigned_babs']}, "
            f"exact_duplicate_text_groups={summary['exact_duplicate_text_groups']}, "
            f"records_in_exact_duplicate_text_groups={summary['records_in_exact_duplicate_text_groups']}, "
            f"empty_text={summary['empty_text_records']}, "
            f"empty_text_plain={summary['empty_text_plain_records']}, "
            f"source_records_preserved={summary['source_record_preserved_for_every_passage']}, "
            f"isnad_and_matn={summary['isnad_and_matn']}, isnad_only={summary['isnad_only']}, "
            f"matn_only={summary['matn_only']}, neither_isnad_nor_matn={summary['neither_isnad_nor_matn']}, "
            f"matn_methods={summary['matn_methods']}, matn_confidence={summary['matn_confidence']}, "
            f"text_sha256_verified={summary['text_sha256_verified']}, "
            f"data_sha256={source.data_sha256}, manifest_sha256={source.manifest_sha256}, "
            f"archive_sha256={source.archive_sha256}. Database was not contacted."
        )
        return 0

    # Credentials are loaded only after explicit --apply; never display them.
    from dotenv import load_dotenv
    load_dotenv(BACKEND_ROOT / ".env")
    try:
        from app.knowledge.ingestion.open_hadith_muslim_repository import OpenHadithMuslimRepository

        repository = OpenHadithMuslimRepository(
            supabase_url=os.getenv("SUPABASE_URL", ""),
            secret_key=os.getenv("SUPABASE_SECRET_KEY", ""),
        )
        try:
            result = repository.import_muslim(source)
        finally:
            repository.close()
    except Exception as exc:
        print(f"Muslim import not completed ({type(exc).__name__}): {safe_error_message(exc)}", file=sys.stderr)
        return 2
    print(
        f"Import completed: {result['seen']} seen; {result['inserted']} inserted, "
        f"{result['updated']} updated, {result['skipped']} unchanged."
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
