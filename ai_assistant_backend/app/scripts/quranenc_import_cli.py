from __future__ import annotations

from app.infrastructure.secret_safety import safe_error_message

import argparse
import hashlib
import json
import os
import sys
from collections import Counter

from dotenv import load_dotenv

from app.knowledge.ingestion.quranenc_repository import QuranEncRepository
from app.knowledge.ingestion.quranenc_tafsir import QuranEncClient, load_moyassar, load_saadi

BACKEND_ROOT = __import__("pathlib").Path(__file__).resolve().parents[2]
BOOKS = {
    "moyassar": (load_moyassar, "التفسير الميسر", "مجمع الملك فهد لطباعة المصحف الشريف"),
    "saadi": (load_saadi, "تيسير الكريم الرحمن في تفسير كلام المنان", "عبد الرحمن بن ناصر السعدي"),
}


def main(book: str, argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=f"Validate and optionally import QuranEnc {book} tafsir.")
    parser.add_argument("--apply", action="store_true", help="Explicitly write validated content to Supabase.")
    args = parser.parse_args(argv)
    loader, title, author = BOOKS[book]
    client = QuranEncClient()
    try:
        source = loader(client)
    except Exception as exc:
        print(f"QuranEnc import not completed ({type(exc).__name__}): {safe_error_message(exc)}", file=sys.stderr)
        client.close()
        return 2
    client.close()
    if not args.apply:
        response_digest = hashlib.sha256("".join(source.raw_sha256).encode("ascii")).hexdigest()
        details = ""
        if book == "saadi":
            serialized = [json.dumps(p.locator["quranenc_block"], ensure_ascii=False, sort_keys=True,
                                     separators=(",", ":")) for p in source.passages]
            duplicate_extras = sum(n - 1 for n in Counter(serialized).values() if n > 1)
            repeated_id_extras = sum(n - 1 for n in Counter(str(p.locator["quranenc_id"])
                                                               for p in source.passages).values() if n > 1)
            zero_ranges = sum(p.locator["from_aya"] == p.locator["to_aya"] == 0 for p in source.passages)
            details = (f", retained exact duplicate blocks={duplicate_extras}, repeated ID occurrences="
                       f"{repeated_id_extras}, retained 0:0 blocks={zero_ranges}")
        print(f"Dry run passed: key={source.key}, version={source.version}, passages={len(source.passages)}{details}, "
              f"content SHA-256={source.source_sha256}, API responses={len(source.raw_sha256)}, "
              f"combined response-hashes SHA-256={response_digest}. Database was not contacted.")
        return 0
    load_dotenv(BACKEND_ROOT / ".env")
    try:
        repository = QuranEncRepository(supabase_url=os.getenv("SUPABASE_URL", ""),
                                         secret_key=os.getenv("SUPABASE_SECRET_KEY", ""))
        try:
            result = repository.import_tafsir(source, title=title, author=author)
        finally:
            repository.close()
    except Exception as exc:
        print(f"Import not completed ({type(exc).__name__}): {safe_error_message(exc)}", file=sys.stderr)
        return 2
    print(f"Import completed: {result['seen']} blocks seen; {result['inserted']} inserted, "
          f"{result['updated']} updated, {result['skipped']} unchanged.")
    return 0
