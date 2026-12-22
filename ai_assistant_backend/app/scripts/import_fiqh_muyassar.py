from __future__ import annotations

from app.infrastructure.secret_safety import safe_error_message

import argparse
import json
import os
from pathlib import Path
import sys

from app.knowledge.ingestion.fiqh_muyassar import (
    FiqhMuyassarValidationError,
    RightsDecisionError,
    parse_source_dir,
    rights_decision_error,
    summarize,
)


BACKEND_ROOT = Path(__file__).resolve().parents[2]
DEFAULT_SOURCE_DIR = BACKEND_ROOT / "data" / "sources" / "fiqh_muyassar" / "shamela_22726"
DEFAULT_RIGHTS_DECISION = (
    BACKEND_ROOT.parent / "reports" / "fiqh_source_audit" / "fiqh_muyassar" / "rights_decision.json"
)


def main(argv: list[str] | None = None) -> int:
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8")
    parser = argparse.ArgumentParser(
        description="Validate the pinned al-Fiqh al-Muyassar source. Dry Run is the default."
    )
    parser.add_argument("--source-dir", type=Path, default=DEFAULT_SOURCE_DIR)
    parser.add_argument("--rights-decision", type=Path, default=DEFAULT_RIGHTS_DECISION)
    parser.add_argument("--apply", action="store_true", help="Write the approved source into the existing knowledge schema.")
    args = parser.parse_args(argv)
    try:
        source = parse_source_dir(args.source_dir)
    except (FiqhMuyassarValidationError, OSError) as exc:
        print(f"Source validation failed ({type(exc).__name__}): {safe_error_message(exc)}", file=sys.stderr)
        return 2

    if not args.apply:
        summary = summarize(source)
        try:
            rights_decision_error(args.rights_decision, source)
        except RightsDecisionError:
            summary["rights_status"] = "pending"
        else:
            decision = json.loads(args.rights_decision.read_text(encoding="utf-8"))
            summary["rights_status"] = "approved"
            summary["rights_decision_basis"] = decision["decision_basis"]
        print("Dry run passed: " + json.dumps(summary, ensure_ascii=False, sort_keys=True)
              + ". Database was not contacted.")
        return 0

    try:
        rights_decision_error(args.rights_decision, source)
    except RightsDecisionError as exc:
        print(f"Import blocked ({type(exc).__name__}): {safe_error_message(exc)} No database connection was opened.", file=sys.stderr)
        return 3

    # Secrets and PostgREST modules are only loaded after the explicit rights gate.
    from dotenv import load_dotenv

    load_dotenv(BACKEND_ROOT / ".env")
    from app.knowledge.ingestion.fiqh_muyassar_repository import FiqhMuyassarRepository

    repository = FiqhMuyassarRepository(
        supabase_url=os.getenv("SUPABASE_URL", ""),
        secret_key=os.getenv("SUPABASE_SECRET_KEY", ""),
        rights_decision=json.loads(args.rights_decision.read_text(encoding="utf-8")),
    )
    try:
        result = repository.import_source(source)
    except Exception as exc:
        print(f"Import failed ({type(exc).__name__}): {safe_error_message(exc)}", file=sys.stderr)
        return 4
    finally:
        repository.close()
    print("Import completed: " + json.dumps(result, ensure_ascii=False, sort_keys=True))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
