from __future__ import annotations

from app.infrastructure.secret_safety import safe_error_message

import argparse
import json
import os
from pathlib import Path
import sys

from app.knowledge.ingestion.openiti_bidayat import (
    DEFAULT_AUDIT_MANIFEST,
    DEFAULT_RIGHTS_DECISION,
    DEFAULT_SOURCE,
    DEFAULT_YAML,
    OpenITIBidayatValidationError,
    RightsDecisionError,
    load_source_file,
    summarize_source,
    validate_rights_decision,
)


BACKEND_ROOT = Path(__file__).resolve().parents[2]


def main(argv: list[str] | None = None) -> int:
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8")
    parser = argparse.ArgumentParser(
        description=(
            "Validate the pinned OpenITI Bidayat al-Mujtahid source. Dry Run is the default; "
            "database writes require --apply and a separate human rights decision."
        )
    )
    parser.add_argument("--source-file", type=Path, default=DEFAULT_SOURCE)
    parser.add_argument("--yaml-file", type=Path, default=DEFAULT_YAML)
    parser.add_argument("--audit-manifest", type=Path, default=DEFAULT_AUDIT_MANIFEST)
    parser.add_argument("--apply", action="store_true", help="Write rows to Supabase after all gates pass.")
    parser.add_argument(
        "--rights-decision",
        type=Path,
        default=DEFAULT_RIGHTS_DECISION,
        help="Human-approved JSON decision matching this source hash and CC BY-NC-SA conditions.",
    )
    args = parser.parse_args(argv)

    try:
        source = load_source_file(
            args.source_file,
            yaml_path=args.yaml_file,
            audit_manifest_path=args.audit_manifest,
        )
    except (OpenITIBidayatValidationError, OSError) as exc:
        print(f"OpenITI Bidayat validation failed ({type(exc).__name__}): {safe_error_message(exc)}", file=sys.stderr)
        return 2

    if not args.apply:
        summary = summarize_source(source)
        try:
            rights_decision = validate_rights_decision(args.rights_decision, source)
        except (RightsDecisionError, OpenITIBidayatValidationError):
            summary["rights_status"] = "pending"
        else:
            summary["rights_status"] = "approved"
            summary["rights_decision_basis"] = rights_decision["decision_basis"]
        print(
            "Dry run passed: "
            + json.dumps(summary, ensure_ascii=False, sort_keys=True)
            + ". Database was not contacted."
        )
        return 0

    try:
        rights_decision = validate_rights_decision(args.rights_decision, source)
    except (RightsDecisionError, OpenITIBidayatValidationError) as exc:
        print(
            f"Import blocked ({type(exc).__name__}): {safe_error_message(exc)} No database connection was opened.",
            file=sys.stderr,
        )
        return 3

    # Do not load environment files, secrets, or the repository adapter before the
    # rights gate above succeeds. The caller must explicitly pass --apply as well.
    from dotenv import load_dotenv

    load_dotenv(BACKEND_ROOT / ".env")
    try:
        from app.knowledge.ingestion.openiti_bidayat_repository import OpenITIBidayatRepository

        repository = OpenITIBidayatRepository(
            supabase_url=os.getenv("SUPABASE_URL", ""),
            secret_key=os.getenv("SUPABASE_SECRET_KEY", ""),
            source=source,
            rights_decision=rights_decision,
        )
        try:
            result = repository.import_source(source)
        finally:
            repository.close()
    except Exception as exc:
        print(f"OpenITI Bidayat import failed ({type(exc).__name__}).", file=sys.stderr)
        return 4
    print("Import completed: " + json.dumps(result, ensure_ascii=False, sort_keys=True))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
