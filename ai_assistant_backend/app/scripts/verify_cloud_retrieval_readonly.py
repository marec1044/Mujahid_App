"""Small, read-only Cloud retrieval smoke check; prints no passage text or secrets."""
from __future__ import annotations

import os
import sys
import argparse
import asyncio
import hashlib
import json
from collections import Counter
from itertools import islice
from pathlib import Path
from urllib.parse import urlparse

from dotenv import load_dotenv

BACKEND_ROOT = Path(__file__).resolve().parents[2]
EXPECTED_HOST = "lscfoklywbsypngrjkkn.supabase.co"
sys.path.insert(0, str(BACKEND_ROOT))

from app.knowledge.ingestion.supabase_rest import SupabaseImportError, SupabaseKnowledgeRepository  # noqa: E402
from app.knowledge.retrieval.cloud_provider import (  # noqa: E402
    CacheDiagnostics,
    CloudKnowledgeRetrievalProvider,
    CloudRecordValidationError,
    RefreshReport,
    SupabaseCloudCorpusReader,
    create_cloud_retrieval_provider,
)

def _file_sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def _validate_active_cache(provider: CloudKnowledgeRetrievalProvider, report: RefreshReport,
                           diagnostics: CacheDiagnostics) -> tuple[bool, Counter, Counter, int, int, int]:
    """Independently validate cache manifest and aggregate safe corpus diagnostics."""
    cache_dir = provider._settings.cache_dir
    active_path = cache_dir / "active.json"
    try:
        manifest = json.loads(active_path.read_text(encoding="utf-8"))
        filename = manifest.get("filename")
        if not isinstance(filename, str) or Path(filename).name != filename:
            return False, Counter(), Counter(), 0, 0, 0
        corpus_path = cache_dir / filename
        expected_hash = manifest.get("sha256")
        manifest_ok = (
            manifest.get("format_version") == 1
            and manifest.get("record_count") == report.records == diagnostics.record_count
            and expected_hash == report.cache_sha256 == diagnostics.cache_sha256
            and manifest.get("fts_probe_hits") == report.fts_probe_hits
            and report.fts_probe_hits >= 1
            and isinstance(expected_hash, str)
            and _file_sha256(corpus_path) == expected_hash
            and manifest.get("eligibility") == [
                "rights_status=approved", "review_status=approved", "publication_status=published"
            ]
        )
        if not manifest_ok:
            return False, Counter(), Counter(), 0, 0, 0
        passage_types: Counter = Counter()
        work_types: Counter = Counter()
        eligible = hash_present = hash_null = total = 0
        prior_id: str | None = None
        with corpus_path.open("r", encoding="utf-8", newline="") as stream:
            for line in stream:
                record = json.loads(line)
                passage, edition, work = record["passage"], record["edition"], record["work"]
                passage_id = passage["id"]
                if not isinstance(passage_id, str) or (prior_id is not None and passage_id <= prior_id):
                    return False, Counter(), Counter(), 0, 0, 0
                prior_id = passage_id
                total += 1
                passage_types[passage["passage_type"]] += 1
                work_types[work["work_type"]] += 1
                if (edition.get("rights_status"), edition.get("review_status"), edition.get("publication_status")) == (
                    "approved", "approved", "published"
                ):
                    eligible += 1
                else:
                    return False, Counter(), Counter(), 0, 0, 0
                if edition.get("id") != passage.get("source_edition_id") or work.get("id") != edition.get("source_work_id"):
                    return False, Counter(), Counter(), 0, 0, 0
                quran_meta = record.get("quran_metadata")
                hadith_meta = record.get("hadith_metadata")
                if passage.get("passage_type") == "quran":
                    if not isinstance(quran_meta, dict) or quran_meta.get("passage_id") != passage_id or quran_meta.get("source_edition_id") != edition.get("id") or quran_meta.get("passage_type") != "quran":
                        return False, Counter(), Counter(), 0, 0, 0
                elif quran_meta is not None:
                    return False, Counter(), Counter(), 0, 0, 0
                if hadith_meta is not None and (
                    passage.get("passage_type") != "hadith"
                    or hadith_meta.get("passage_id") != passage_id
                    or hadith_meta.get("source_edition_id") != edition.get("id")
                    or hadith_meta.get("passage_type") != "hadith"
                ):
                    return False, Counter(), Counter(), 0, 0, 0
                content_hash = passage.get("content_sha256")
                if content_hash is None:
                    hash_null += 1
                else:
                    actual_hash = hashlib.sha256(passage["original_text"].encode("utf-8")).hexdigest()
                    if content_hash.lower() != actual_hash:
                        return False, Counter(), Counter(), 0, 0, 0
                    hash_present += 1
        return (manifest_ok and total == report.records and eligible == report.records
                and total == manifest.get("record_count")), passage_types, work_types, eligible, hash_present, hash_null
    except (OSError, ValueError, TypeError, KeyError, AttributeError):
        return False, Counter(), Counter(), 0, 0, 0


async def _run_full_verification(provider: CloudKnowledgeRetrievalProvider) -> int:
    """Run exactly one complete read-only refresh followed by local checks."""
    report = await provider.refresh()
    if report.outcome != "success":
        print(f"FULL refresh=FAIL records={report.records} pages={report.pages} rejected={report.rejected} "
              f"failure_category={report.failure_category or 'unknown'}; cache_activation=not_confirmed")
        return 3
    diagnostics = await provider.diagnostics()
    cache_ok, passage_types, work_types, eligible, hash_present, hash_null = _validate_active_cache(
        provider, report, diagnostics
    )
    print(f"FULL refresh=PASS records={report.records} pages={report.pages} rejected={report.rejected}")
    print(f"COUNTS eligible={eligible} rejected={report.rejected} passage_types={json.dumps(dict(sorted(passage_types.items())), sort_keys=True)} "
          f"work_types={json.dumps(dict(sorted(work_types.items())), sort_keys=True)}")
    print(f"INTEGRITY relationships_identity={'PASS' if cache_ok else 'FAIL'} hashes={'PASS' if cache_ok else 'FAIL'} "
          f"hash_present={hash_present} hash_null={hash_null} pagination_order_duplicates={'PASS' if cache_ok else 'FAIL'}")
    print(f"CACHE manifest={'PASS' if cache_ok else 'FAIL'} active={diagnostics.active} records={diagnostics.record_count} "
          f"snapshot_fingerprint={diagnostics.cache_sha256 or 'none'}")
    fts_ok = cache_ok and diagnostics.active and diagnostics.record_count == report.records and report.fts_probe_hits >= 1
    print(f"FTS5 indexed_term_probe={'PASS' if fts_ok else 'FAIL'} results={report.fts_probe_hits if fts_ok else 0}")
    if cache_ok and fts_ok:
        print("FINAL result=PASS")
        return 0
    restored = await provider.restore_previous_cache()
    print(f"ROLLBACK previous_cache={'PASS' if restored else 'FAIL'}")
    print("FINAL result=FAIL")
    return 4


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--diagnose-first-record", action="store_true",
                        help="Read only the first eligible source_passages record and report a safe rule code on rejection.")
    parser.add_argument("--full", action="store_true",
                        help="Refresh the complete eligible cache once, validate its manifest, and probe the staged FTS5 index.")
    args = parser.parse_args()
    if args.full and args.diagnose_first_record:
        parser.error("--full and --diagnose-first-record cannot be used together")
    load_dotenv(BACKEND_ROOT / ".env")
    url = os.getenv("SUPABASE_URL", "").strip()
    secret_key = os.getenv("SUPABASE_SECRET_KEY", "").strip()
    if not url or not secret_key:
        print("SKIPPED: SUPABASE_URL or SUPABASE_SECRET_KEY is unavailable; values were not displayed.")
        return 2
    if urlparse(url).hostname != EXPECTED_HOST:
        print("SKIPPED: configured project host does not match the expected project; value was not displayed.")
        return 2

    if args.full:
        provider = create_cloud_retrieval_provider(BACKEND_ROOT)
        try:
            return asyncio.run(_run_full_verification(provider))
        except Exception as exc:
            print(f"FULL result=FAIL stage=verification error_category={type(exc).__name__}; sensitive data was not displayed.")
            return 4
        finally:
            close = getattr(provider._retriever, "close", None)
            if close is not None:
                close()

    repository = SupabaseKnowledgeRepository(supabase_url=url, secret_key=secret_key, timeout_seconds=15)
    reader = SupabaseCloudCorpusReader(repository, page_size=1 if args.diagnose_first_record else 2)
    try:
        if args.diagnose_first_record:
            record = next(reader.iter_eligible_records(), None)
            if record is None:
                print("NO_RECORD: eligible source_passages query returned no record; body and credentials were not displayed.")
                return 1
            print("PASS: first eligible source_passages record validated; record fields and text were not displayed.")
            return 0
        # Two pages at most; never dumps or builds the full corpus/cache.
        records = list(islice(reader.iter_eligible_records(), 4))
        ids = [record["passage"]["id"] for record in records]
        text_valid = all(isinstance(record["passage"].get("original_text"), str) for record in records)
        eligible = all(
            (record["edition"].get("rights_status"), record["edition"].get("review_status"),
             record["edition"].get("publication_status")) == ("approved", "approved", "published")
            for record in records
        )
        passed = len(records) == 4 and len(set(ids)) == len(ids) and ids == sorted(ids) and text_valid and eligible and reader.stats.pages == 2
        print(
            f"{'PASS' if passed else 'FAIL'}: records={len(records)} pages={reader.stats.pages} "
            f"unique_and_ordered={len(set(ids)) == len(ids) and ids == sorted(ids)} "
            f"original_text_present={text_valid} all_three_eligibility_filters={eligible}; "
            "secrets and passage text were not displayed."
        )
        return 0 if passed else 1
    except SupabaseImportError as exc:
        print(f"FAILED: {exc}")
        return 3
    except CloudRecordValidationError as exc:
        if args.diagnose_first_record:
            print(f"FAILED: table=source_passages page={reader.stats.pages} rule={exc.rule_id} field={exc.field} "
                  f"expected={exc.expected} actual_category={exc.actual_category}; no record values were displayed.")
            return 3
        print("FAILED: local validation error type=CloudRecordValidationError; no secret or passage text displayed.")
        return 3
    except Exception as exc:
        print(f"FAILED: local validation error type={type(exc).__name__}; no secret or passage text displayed.")
        return 3
    finally:
        repository.close()


if __name__ == "__main__":
    raise SystemExit(main())
