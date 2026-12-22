from __future__ import annotations

from app.infrastructure.secret_safety import safe_error_message

import argparse
import json
import os
import sys
from pathlib import Path

from dotenv import load_dotenv

from app.knowledge.ingestion.tanzil_quran import DEFAULT_SOURCE_PATH, parse_tanzil_file
from app.knowledge.ingestion.verify_tanzil_quran import (
    ReadOnlyVerificationError,
    SupabaseReadOnlyRestClient,
    introspect_knowledge_schema,
    verify_tanzil_rows,
)

BACKEND_ROOT = Path(__file__).resolve().parents[2]


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description="Read-only exact comparison of the local Tanzil file with Supabase knowledge rows."
    )
    parser.add_argument(
        "--page-size", type=int, default=1000,
        help="Number of Supabase rows to request per GET page (default: 1000).",
    )
    return parser


def main(argv: list[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    if not 1 <= args.page_size <= 1000:
        print("Verification not completed: --page-size must be from 1 through 1000.", file=sys.stderr)
        return 2

    try:
        source = parse_tanzil_file(BACKEND_ROOT / DEFAULT_SOURCE_PATH)
        load_dotenv(BACKEND_ROOT / ".env")
        client = SupabaseReadOnlyRestClient(
            supabase_url=os.getenv("SUPABASE_URL", ""),
            secret_key=os.getenv("SUPABASE_SECRET_KEY", ""),
        )
        try:
            schema = introspect_knowledge_schema(client)
            report = verify_tanzil_rows(source, schema=schema, client=client, page_size=args.page_size)
        finally:
            client.close()
    except (FileNotFoundError, ValueError, RuntimeError) as exc:
        # Exceptions from the REST adapter are sanitized and never include headers or response bodies.
        print(f"Verification not completed: {safe_error_message(exc)}", file=sys.stderr)
        return 2
    except Exception as exc:
        print(f"Verification not completed ({type(exc).__name__}); details suppressed.", file=sys.stderr)
        return 2

    print(json.dumps(report.as_dict(), ensure_ascii=False, indent=2))
    return 0 if report.passed else 1


if __name__ == "__main__":
    raise SystemExit(main())
