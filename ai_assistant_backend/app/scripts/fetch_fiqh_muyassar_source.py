from __future__ import annotations

from app.infrastructure.secret_safety import safe_error_message

import argparse
from pathlib import Path
from urllib.request import Request, urlopen

from app.knowledge.ingestion.fiqh_muyassar import (
    BOOK_URL,
    EXPECTED_FILES,
    PAGE_FILES,
    FiqhMuyassarValidationError,
    parse_source_dir,
)
from app.scripts.import_fiqh_muyassar import DEFAULT_SOURCE_DIR


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Fetch the audited Shamela 22726 HTML snapshot; no database access.")
    parser.add_argument("--output-dir", type=Path, default=DEFAULT_SOURCE_DIR)
    args = parser.parse_args(argv)
    args.output_dir.mkdir(parents=True, exist_ok=True)
    for name in (*EXPECTED_FILES, *PAGE_FILES):
        url = f"{BOOK_URL}/{name[:-5]}" if name.endswith(".html") else f"{BOOK_URL}/meta.json"
        request = Request(url, headers={"User-Agent": "MujahidKnowledgeLibrarySourceAudit/1.0"})
        with urlopen(request, timeout=60) as response:
            data = response.read()
        import hashlib
        actual_sha = hashlib.sha256(data).hexdigest()
        if name in EXPECTED_FILES:
            expected_bytes, expected_sha = EXPECTED_FILES[name]
            if len(data) != expected_bytes or actual_sha != expected_sha:
                raise SystemExit(f"Pinned source metadata drift in {name}; expected {expected_sha}, got {actual_sha}.")
        (args.output_dir / name).write_bytes(data)
        print(f"saved {name}: {len(data)} bytes sha256={actual_sha}")
    try:
        source = parse_source_dir(args.output_dir)
    except FiqhMuyassarValidationError as exc:
        raise SystemExit(f"Fetched text does not match the audited source: {safe_error_message(exc)}") from None
    print(f"verified text sha256={source.source_sha256} passages={len(source.passages)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
