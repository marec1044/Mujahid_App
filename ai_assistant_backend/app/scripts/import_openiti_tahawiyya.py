from __future__ import annotations

from app.infrastructure.secret_safety import safe_error_message

import argparse
import json
import sys

from app.knowledge.ingestion.openiti_tahawiyya import load_source, summarize


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Validate the pinned OpenITI Tahawiyya source locally (Dry Run only)."
    )
    parser.add_argument("--source-file", help="Optional path to the pinned OpenITI text file.")
    args = parser.parse_args(argv)
    try:
        from pathlib import Path
        source = load_source(Path(args.source_file)) if args.source_file else load_source()
    except Exception as exc:
        print(f"OpenITI Tahawiyya validation failed ({type(exc).__name__}): {safe_error_message(exc)}", file=sys.stderr)
        return 2
    print("Dry run passed: " + json.dumps(summarize(source), ensure_ascii=False, sort_keys=True)
          + ". No database client was loaded or contacted.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
