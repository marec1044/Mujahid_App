from __future__ import annotations

from app.infrastructure.secret_safety import safe_error_message

import argparse
import os
from pathlib import Path
import sys

from app.knowledge.ingestion.jaguar_hisn_muslim import load_archive, summarize


BACKEND_ROOT = Path(__file__).resolve().parents[2]


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Validate Jaguar16 Hisn v1.1.0 (dry-run unless --apply is explicitly supplied)."
    )
    parser.add_argument("--archive", required=True, type=Path,
                        help="Path to the official collections-json.zip release archive.")
    parser.add_argument("--apply", action="store_true",
                        help="Explicitly write validated records to Supabase; not used in this task.")
    args = parser.parse_args(argv)
    try:
        source = load_archive(args.archive)
    except Exception as exc:
        print(f"Jaguar Hisn validation failed ({type(exc).__name__}): {safe_error_message(exc)}", file=sys.stderr)
        return 2

    report = summarize(source)
    if not args.apply:
        print(
            "Dry run passed: "
            f"release={report['release']}, chapters={report['chapters']}, duas={report['duas']}, "
            f"unique_source_ids={report['unique_source_ids']}, unique_passage_keys={report['unique_passage_keys']}, "
            f"chapters_with_duas={report['chapters_with_duas']}, empty_arabic_text={report['empty_arabic_text']}, "
            f"missing_hisn_reference={report['missing_hisn_reference']}, "
            f"duplicate_source_references={report['duplicate_source_references']}, "
            f"unique_source_references={report['unique_source_references']}, "
            f"duplicate_source_urls={report['duplicate_source_urls']}, "
            f"unique_source_urls={report['unique_source_urls']}, "
            f"exact_duplicate_text_groups={report['exact_duplicate_text_groups']}, "
            f"rows_in_exact_duplicate_text_groups={report['rows_in_exact_duplicate_text_groups']}, "
            f"duplicate_text_ids={report['duplicate_text_ids']}, "
            f"all_text_hashes_verified={report['all_text_hashes_verified']}, "
            f"translations_or_transliterations_imported={report['translations_or_transliterations_imported']}, "
            f"archive_sha256={report['archive_sha256']}, data_sha256={report['data_sha256']}, "
            "database was not contacted."
        )
        return 0

    from dotenv import load_dotenv
    load_dotenv(BACKEND_ROOT / ".env")
    try:
        from app.knowledge.ingestion.jaguar_hisn_repository import JaguarHisnRepository

        repository = JaguarHisnRepository(
            supabase_url=os.getenv("SUPABASE_URL", ""),
            secret_key=os.getenv("SUPABASE_SECRET_KEY", ""),
        )
        try:
            result = repository.import_hisn(source)
        finally:
            repository.close()
    except Exception as exc:
        print(f"Hisn import not completed ({type(exc).__name__}): {safe_error_message(exc)}", file=sys.stderr)
        return 2
    print(
        f"Import completed: {result['seen']} seen; {result['inserted']} inserted, "
        f"{result['updated']} updated, {result['skipped']} unchanged."
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
