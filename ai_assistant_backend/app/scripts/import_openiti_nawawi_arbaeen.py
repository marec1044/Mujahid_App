from __future__ import annotations

from app.infrastructure.secret_safety import safe_error_message

import argparse
import json
import os
from pathlib import Path
import sys

from app.knowledge.ingestion.openiti_nawawi_arbaeen import load_source_file, summarize_source


BACKEND_ROOT = Path(__file__).resolve().parents[2]
DEFAULT_SOURCE = BACKEND_ROOT / "data" / "sources" / "hadith" / "openiti" / (
    "0676Nawawi.ArbacunaNawawiyya.Shamela0012836-ara1.mARkdown"
)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Validate the pinned OpenITI al-Arba'in al-Nawawiyya source (dry-run by default)."
    )
    parser.add_argument("--source-file", type=Path, default=DEFAULT_SOURCE,
                        help="Path to the pinned OpenITI mARkdown file.")
    parser.add_argument("--apply", action="store_true",
                        help="Explicitly write validated rows to Supabase; never used by default.")
    args = parser.parse_args(argv)
    try:
        source = load_source_file(args.source_file)
    except Exception as exc:
        print(f"OpenITI al-Arba'in validation failed ({type(exc).__name__}): {safe_error_message(exc)}", file=sys.stderr)
        return 2

    summary = summarize_source(source)
    if not args.apply:
        print("Dry run passed: " + json.dumps(summary, ensure_ascii=False, sort_keys=True)
              + ". Database was not contacted.")
        return 0

    # Secrets are read only after the explicit --apply flag; never print them.
    from dotenv import load_dotenv
    load_dotenv(BACKEND_ROOT / ".env")
    try:
        from app.knowledge.ingestion.openiti_nawawi_repository import OpenITINawawiRepository

        repository = OpenITINawawiRepository(
            supabase_url=os.getenv("SUPABASE_URL", ""),
            secret_key=os.getenv("SUPABASE_SECRET_KEY", ""),
        )
        try:
            result = repository.import_arbaeen(source)
        finally:
            repository.close()
    except Exception as exc:
        print(f"OpenITI al-Arba'in import not completed ({type(exc).__name__}): {safe_error_message(exc)}", file=sys.stderr)
        return 2
    print("Import completed: " + json.dumps(result, ensure_ascii=False, sort_keys=True))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
