from __future__ import annotations

from app.infrastructure.secret_safety import safe_error_message

from collections import Counter
import hashlib
import json
import os
from pathlib import Path
import sys
from urllib.parse import urlparse
import zipfile

from app.knowledge.ingestion.open_hadith_bukhari import (
    DATA_PATH as BUKHARI_PATH,
    EXPECTED_ARCHIVE_SHA256 as BUKHARI_ARCHIVE_SHA,
    EXPECTED_DATA_SHA256 as BUKHARI_DATA_SHA,
    OpenHadithValidationError,
    parse_release_bytes as parse_bukhari,
    summarize_source as summarize_bukhari,
)
from app.knowledge.ingestion.open_hadith_muslim import (
    DATA_PATH as MUSLIM_PATH,
    EXPECTED_ARCHIVE_SHA256 as MUSLIM_ARCHIVE_SHA,
    EXPECTED_DATA_SHA256 as MUSLIM_DATA_SHA,
    EXPECTED_MANIFEST_SHA256 as MUSLIM_MANIFEST_SHA,
    EXPECTED_RECORDS as MUSLIM_COUNT,
    OpenHadithMuslimValidationError,
    parse_release_bytes as parse_muslim,
    summarize_source as summarize_muslim,
)
from app.knowledge.ingestion.supabase_rest import SupabaseKnowledgeRepository


BACKEND_ROOT = Path(__file__).resolve().parents[2]
PROJECT_ROOT = BACKEND_ROOT.parent
SOURCE_DIR = BACKEND_ROOT / "data" / "sources" / "hadith" / "open_hadith_data_v0.1.0"
ARCHIVE_PATH = SOURCE_DIR / "open-hadith-data-0.1.0.zip"
EXTRACTED_DIR = SOURCE_DIR / "jsonl"
REPORT_PATH = PROJECT_ROOT / "reports" / "knowledge_library_audit" / "open_hadith_data_source_verification.md"
PAGE_SIZE = 500

BUKHARI_EDITION_KEY = "open-hadith-data-bukhari-v0-1-0"
MUSLIM_EDITION_KEY = "open-hadith-data-muslim-v0-1-0-shamela-711"
MUSLIM_NUMBERING_SCHEME = "open-hadith-data v0.1.0 base-edition printed number; see numbers and refs"


def sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def read_all(repo: SupabaseKnowledgeRepository, table: str, select: str, order: str, **filters: str) -> list[dict]:
    result: list[dict] = []
    offset = 0
    while True:
        page = repo._request("GET", table, params={
            "select": select, "limit": str(PAGE_SIZE), "offset": str(offset),
            "order": order, **filters,
        })
        result.extend(page)
        if len(page) < PAGE_SIZE:
            return result
        offset += len(page)


def extract_verified_gzip(archive: bytes, relative_path: str, expected_sha: str, output: Path) -> tuple[bytes, str]:
    with zipfile.ZipFile(__import__("io").BytesIO(archive)) as bundle:
        matches = [name for name in bundle.namelist()
                   if name == relative_path or name.endswith("/" + relative_path)]
        if len(matches) != 1:
            raise ValueError(f"Expected exactly one archive entry for {relative_path}; found {len(matches)}.")
        payload = bundle.read(matches[0])
    digest = sha256(payload)
    if digest != expected_sha:
        raise ValueError(f"Compressed source SHA-256 mismatch for {relative_path}; extraction stopped.")
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_bytes(payload)
    return payload, digest


def expected_metadata(collection: str, records: tuple) -> tuple[list[dict], dict[str, dict]]:
    number_counts = Counter(
        r.number for r in records
        if (r.number is not None if collection == "muslim" else True)
    )
    candidates: list[dict] = []
    candidate_by_key: dict[str, dict] = {}
    for record in records:
        number = record.number
        if number is None or number_counts[number] != 1:
            continue
        if collection == "bukhari":
            fields = record.source_fields
            kitab = fields.get("kitab") or {}
            bab = fields.get("bab") or {}
            scheme = record.locator["numbering_scheme"]
        else:
            fields = record.source_record
            kitab = fields.get("kitab") or {}
            bab = fields.get("bab") or {}
            scheme = MUSLIM_NUMBERING_SCHEME
        row = {
            "passage_key": record.passage_key,
            "numbering_scheme": scheme,
            "hadith_number": str(number),
            "alternate_numbers": [],
            "book_reference": kitab.get("title") if isinstance(kitab.get("title"), str) else None,
            "chapter_reference": bab.get("title") if isinstance(bab.get("title"), str) else None,
            "narrator_text": None,
        }
        candidates.append(row)
        candidate_by_key[record.passage_key] = row
    return candidates, candidate_by_key


def verify_cloud_collection(repo: SupabaseKnowledgeRepository, label: str, edition_key: str,
                            records: tuple, collection: str) -> dict:
    editions = read_all(repo, "source_editions",
                        "id,source_work_id,edition_key,edition_title,content_checksum,source_uri",
                        "id.asc", edition_key=f"eq.{edition_key}")
    if len(editions) != 1:
        return {"status": "blocked", "edition_count": len(editions),
                "reason": "Could not identify exactly one matching source edition."}
    edition = editions[0]
    edition_id = str(edition["id"])
    passages = read_all(repo, "source_passages",
                        "id,passage_key,passage_type,locator,content_sha256",
                        "passage_key.asc", source_edition_id=f"eq.{edition_id}")
    metadata = read_all(repo, "hadith_metadata",
                        "passage_id,source_edition_id,passage_type,numbering_scheme,hadith_number,alternate_numbers,book_reference,chapter_reference,narrator_text",
                        "passage_id.asc", source_edition_id=f"eq.{edition_id}")
    source_by_key = {r.passage_key: r for r in records}
    cloud_by_key = {str(r.get("passage_key")): r for r in passages}
    source_keys = set(source_by_key)
    cloud_keys = set(cloud_by_key)
    missing_keys = sorted(source_keys - cloud_keys)
    extra_keys = sorted(cloud_keys - source_keys)
    passage_mismatches: list[str] = []
    for passage_key in source_keys & cloud_keys:
        source = source_by_key[passage_key]
        cloud = cloud_by_key[passage_key]
        if (cloud.get("passage_type") != "hadith"
                or cloud.get("locator") != source.locator
                or cloud.get("content_sha256") != source.content_sha256):
            passage_mismatches.append(passage_key)
    candidates, candidate_by_key = expected_metadata(collection, records)
    cloud_metadata_by_pid = {str(row.get("passage_id")): row for row in metadata}
    passage_id_by_key = {key: str(row.get("id")) for key, row in cloud_by_key.items()}
    expected_by_pid = {
        passage_id_by_key[key]: {**candidate, "passage_key": key,
                                  "source_edition_id": edition_id, "passage_type": "hadith"}
        for key, candidate in candidate_by_key.items() if key in passage_id_by_key
    }
    unexpected_metadata = [pid for pid in cloud_metadata_by_pid if pid not in expected_by_pid]
    metadata_mismatches: list[str] = []
    metadata_missing: list[str] = []
    compare_fields = ("source_edition_id", "passage_type", "numbering_scheme", "hadith_number",
                      "alternate_numbers", "book_reference", "chapter_reference", "narrator_text")
    for pid, expected in expected_by_pid.items():
        actual = cloud_metadata_by_pid.get(pid)
        if actual is None:
            metadata_missing.append(pid)
        elif any(actual.get(field) != expected.get(field) for field in compare_fields):
            metadata_mismatches.append(pid)
    all_passages_match = not (missing_keys or extra_keys or passage_mismatches)
    candidate_keys_linked = [key for key in candidate_by_key if key in cloud_by_key]
    safe_candidate_keys = [key for key in candidate_keys_linked
                           if key not in passage_mismatches and key not in missing_keys]
    safe_missing = [key for key in safe_candidate_keys
                    if passage_id_by_key[key] not in cloud_metadata_by_pid]
    sample_key = safe_missing[0] if safe_missing else (safe_candidate_keys[0] if safe_candidate_keys else None)
    sample = None
    if sample_key:
        record = source_by_key[sample_key]
        passage = cloud_by_key[sample_key]
        meta = candidate_by_key[sample_key]
        sample = {
            "source_record_id": record.source_id,
            "passage_key": sample_key,
            "passage_id": passage.get("id"),
            "source_number": str(record.number),
            "book_reference": meta["book_reference"],
            "chapter_reference": meta["chapter_reference"],
            "locator_exact_match": passage.get("locator") == record.locator,
            "content_sha256_match": passage.get("content_sha256") == record.content_sha256,
            "metadata_currently_exists": str(passage.get("id")) in cloud_metadata_by_pid,
        }
    return {
        "status": "matched" if all_passages_match and not metadata_mismatches and not unexpected_metadata else "mismatch",
        "edition_id": edition_id,
        "edition_key": edition_key,
        "edition_checksum_matches_source_data": edition.get("content_checksum") == (BUKHARI_DATA_SHA if collection == "bukhari" else MUSLIM_DATA_SHA),
        "source_records": len(records),
        "cloud_passages": len(passages),
        "cloud_metadata_rows": len(metadata),
        "source_passage_keys_unique": len(source_by_key) == len(records),
        "cloud_passage_keys_unique": len(cloud_by_key) == len(passages),
        "source_keys_missing_in_cloud": len(missing_keys),
        "cloud_keys_absent_from_source": len(extra_keys),
        "passage_locator_or_hash_mismatches": len(passage_mismatches),
        "metadata_mismatches": len(metadata_mismatches),
        "metadata_rows_without_unique_source_candidate": len(unexpected_metadata),
        "unique_number_candidates": len(candidates),
        "unique_number_candidates_linked_to_cloud": len(candidate_keys_linked),
        "safe_metadata_rows_missing": len(safe_missing) if all_passages_match and not metadata_mismatches and not unexpected_metadata else 0,
        "source_records_without_unique_number": len(records) - len(candidates),
        "source_records_without_number": sum(getattr(r, "number", None) is None for r in records),
        "duplicate_number_rows": (len(records) - len(candidates) - sum(getattr(r, "number", None) is None for r in records)),
        "all_passages_match": all_passages_match,
        "sample": sample,
        "mismatch_examples": (missing_keys + extra_keys + passage_mismatches + metadata_mismatches + unexpected_metadata)[:30],
    }


def main() -> int:
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8")
    if not ARCHIVE_PATH.is_file():
        print(f"Pinned release archive not found: {ARCHIVE_PATH}", file=sys.stderr)
        return 2
    archive = ARCHIVE_PATH.read_bytes()
    archive_sha = sha256(archive)
    if archive_sha != BUKHARI_ARCHIVE_SHA or archive_sha != MUSLIM_ARCHIVE_SHA:
        print("Pinned release archive SHA-256 mismatch; no extraction or Cloud read performed.", file=sys.stderr)
        return 2
    try:
        bukhari_gzip, bukhari_gzip_sha = extract_verified_gzip(
            archive, BUKHARI_PATH, BUKHARI_DATA_SHA, EXTRACTED_DIR / "bukhari.jsonl.gz")
        muslim_gzip, muslim_gzip_sha = extract_verified_gzip(
            archive, MUSLIM_PATH, MUSLIM_DATA_SHA, EXTRACTED_DIR / "muslim.jsonl.gz")
        bukhari = parse_bukhari(archive)
        muslim = parse_muslim(archive)
    except (ValueError, OSError, zipfile.BadZipFile, OpenHadithValidationError, OpenHadithMuslimValidationError) as exc:
        print(f"Pinned archive/data verification failed: {type(exc).__name__}: {safe_error_message(exc)}", file=sys.stderr)
        return 2

    from dotenv import load_dotenv
    load_dotenv(BACKEND_ROOT / ".env")
    url = os.getenv("SUPABASE_URL", "")
    key = os.getenv("SUPABASE_SECRET_KEY", "")
    if not url or not key or not urlparse(url).hostname:
        print("Source files verified, but project Cloud credentials are unavailable; no Cloud read was performed.", file=sys.stderr)
        return 2
    repo = SupabaseKnowledgeRepository(supabase_url=url, secret_key=key, timeout_seconds=120)
    try:
        cloud = {
            "bukhari": verify_cloud_collection(repo, "Sahih al-Bukhari", BUKHARI_EDITION_KEY,
                                                bukhari.records, "bukhari"),
            "muslim": verify_cloud_collection(repo, "Sahih Muslim", MUSLIM_EDITION_KEY,
                                               muslim.records, "muslim"),
        }
    finally:
        repo.close()

    summary = {
        "archive": {"path": str(ARCHIVE_PATH.relative_to(PROJECT_ROOT)), "bytes": len(archive), "sha256": archive_sha,
                    "expected_sha256": BUKHARI_ARCHIVE_SHA, "verified": True,
                    "official_release_url": "https://github.com/samt-qa/open-hadith-data/releases/tag/v0.1.0",
                    "release_asset_url": "https://github.com/samt-qa/open-hadith-data/releases/download/v0.1.0/open-hadith-data-0.1.0.zip"},
        "bukhari_source": {"file": str((EXTRACTED_DIR / "bukhari.jsonl.gz").relative_to(PROJECT_ROOT)),
                           "archive_entry": BUKHARI_PATH, "bytes": len(bukhari_gzip), "sha256": bukhari_gzip_sha,
                           "expected_sha256": BUKHARI_DATA_SHA, "sha_verified": bukhari_gzip_sha == BUKHARI_DATA_SHA,
                           "manifest_sha256": bukhari.manifest_sha256, "count": len(bukhari.records),
                           "summary": summarize_bukhari(bukhari)},
        "muslim_source": {"file": str((EXTRACTED_DIR / "muslim.jsonl.gz").relative_to(PROJECT_ROOT)),
                          "archive_entry": MUSLIM_PATH, "bytes": len(muslim_gzip), "sha256": muslim_gzip_sha,
                          "expected_sha256": MUSLIM_DATA_SHA, "sha_verified": muslim_gzip_sha == MUSLIM_DATA_SHA,
                          "manifest_sha256": muslim.manifest_sha256, "expected_manifest_sha256": MUSLIM_MANIFEST_SHA,
                          "manifest_sha_verified": muslim.manifest_sha256 == MUSLIM_MANIFEST_SHA,
                          "count": len(muslim.records), "summary": summarize_muslim(muslim)},
        "cloud_host": urlparse(url).hostname,
        "cloud": cloud,
        "read_only": True,
        "cloud_writes": 0,
    }
    lines = [
        "# التحقق من مصدر Open Hadith Data للبخاري ومسلم", "",
        f"تاريخ التشغيل UTC: {__import__('datetime').datetime.now(__import__('datetime').timezone.utc).isoformat()}",
        f"المستودع: [samt-qa/open-hadith-data]({summary['archive']['official_release_url']})، الإصدار `v0.1.0`، tag commit الظاهر في صفحة الإصدار `ffffa85`.",
        f"مضيف Cloud الذي قُرئ باستخدام مفتاح الخادم السري: `{summary['cloud_host']}`.",
        "التنزيل من GitHub تم عبر HTTPS مع تحقق TLS الافتراضي مفعّلًا. لم يُجر أي استيراد أو تعديل Cloud.", "",
        "## الأرشيف والملفات المثبتة", "",
        f"- الأرشيف الرسمي: [{Path(summary['archive']['release_asset_url']).name}]({summary['archive']['release_asset_url']})؛ الحجم {summary['archive']['bytes']:,} بايت.",
        f"- الأرشيف المحلي: `{summary['archive']['path']}`؛ SHA-256 `{archive_sha}`؛ المتوقع `{BUKHARI_ARCHIVE_SHA}`؛ **مطابق**.",
        "- لم يُثبّت المستورد commit لبيانات منفردة؛ المرجع المثبت هو release `v0.1.0` داخل أرشيف مثبت ببصمته. ظهر commit الوسم في GitHub بصيغة مختصرة `ffffa85`.", "",
        "| الكتاب | ملف JSONL.gz المحلي | SHA-256 المحسوب | SHA-256 المثبت | السجلات | نتيجة parser |",
        "|---|---|---|---|---:|---|",
        f"| البخاري | `{summary['bukhari_source']['file']}` | `{bukhari_gzip_sha}` | `{BUKHARI_DATA_SHA}` | {len(bukhari.records):,} | {'مطابق' if summary['bukhari_source']['sha_verified'] else 'فشل'} |",
        f"| مسلم | `{summary['muslim_source']['file']}` | `{muslim_gzip_sha}` | `{MUSLIM_DATA_SHA}` | {len(muslim.records):,} | {'مطابق' if summary['muslim_source']['sha_verified'] else 'فشل'} |",
        "",
        f"Manifest SHA-256 المحسوبة من الأرشيف: البخاري `{bukhari.manifest_sha256}` (لا توجد قيمة manifest متوقعة منفصلة في كود البخاري)، مسلم `{muslim.manifest_sha256}` والمتوقعة `{MUSLIM_MANIFEST_SHA}`.",
        "فك parser JSONL بترميز UTF-8 strict، وتحقق من البنية والتعداد وتفرد معرّفات المصدر. لم تُعدّل الملفات المضغوطة أو السجلات.", "",
        "## مقارنة Cloud وDry Run للـmetadata", "",
        "تمت مطابقة `passage_key` و`locator` كاملًا و`content_sha256` ونوع المقطع لكل سجل. لم تُقرأ أجسام النصوص من Cloud؛ بصمتها المحسوبة من النص الأصلي في JSONL قورنت ببصمة Cloud المسجلة. أُبقيت كل قيم الكتاب والباب حرفية كما في المصدر، و`narrator_text` فارغ لأن هذا الفحص لا يحول معرفات/قوائم الرواة إلى نص راوٍ.", "",
        "| الكتاب | سجلات المصدر | مقاطع Cloud | metadata الحالية | أرقام فريدة صالحة كمرشحين | سجلات بلا رقم فريد | التطابق | مرشحو backfill الناقصون الآمنون |",
        "|---|---:|---:|---:|---:|---:|---|---:|",
    ]
    for collection, title in (("bukhari", "صحيح البخاري"), ("muslim", "صحيح مسلم")):
        row = cloud[collection]
        lines.append(f"| {title} | {row.get('source_records')} | {row.get('cloud_passages')} | {row.get('cloud_metadata_rows')} | {row.get('unique_number_candidates')} | {row.get('source_records_without_unique_number')} | {row.get('status')} | {row.get('safe_metadata_rows_missing')} |")
    for collection, title in (("bukhari", "صحيح البخاري"), ("muslim", "صحيح مسلم")):
        row = cloud[collection]
        lines += ["", f"### {title}", "",
                  f"- مفاتيح المصدر الغائبة من Cloud: {row.get('source_keys_missing_in_cloud')}؛ مفاتيح Cloud الزائدة عن المصدر: {row.get('cloud_keys_absent_from_source')}.",
                  f"- اختلافات locator أو بصمة المحتوى أو نوع المقطع: {row.get('passage_locator_or_hash_mismatches')}؛ اختلاف metadata الموجودة: {row.get('metadata_mismatches')}؛ صفوف metadata غير متوقعة: {row.get('metadata_rows_without_unique_source_candidate')}.",
                  f"- checksum الطبعة في Cloud يطابق بصمة ملف JSONL المضغوط: `{row.get('edition_checksum_matches_source_data')}`.",
                  f"- مثال مطابقة: `{row.get('sample')}`.",
                  f"- الصفوف ذات رقم مصدر مكرر التي لا توضع في `hadith_number`: {row.get('duplicate_number_rows')}؛ الصفوف التي لا تحمل رقمًا صريحًا: {row.get('source_records_without_number')}.", ""]
    lines += ["## قرار Dry Run", "",
              f"الأرقام المثبتة في المصدر الفعلي: **البخاري {len(bukhari.records):,} سجلًا؛ {cloud['bukhari'].get('unique_number_candidates'):,} رقمًا فريدًا و{cloud['bukhari'].get('duplicate_number_rows'):,} رقمًا مكررًا**. **مسلم {len(muslim.records):,} سجلًا؛ {cloud['muslim'].get('unique_number_candidates'):,} رقمًا فريدًا و{cloud['muslim'].get('duplicate_number_rows'):,} سجلات ضمن أرقام مكررة و{cloud['muslim'].get('source_records_without_number'):,} بلا رقم صريح.**",
              f"عدد metadata المرشحة الآمنة الناقصة بعد مطابقة Cloud: البخاري {cloud['bukhari'].get('safe_metadata_rows_missing')}، مسلم {cloud['muslim'].get('safe_metadata_rows_missing')}.",
              "الأرقام المكررة أو غير الموجودة بقيت دون `hadith_number`؛ لا استنتاج من ترتيب JSONL أو معرّف المصدر. لا تُنشأ grade/narrator ولا تُكتب metadata في هذه المهمة.", "",
              "## حدود وملاحظات", "",
              "هذا التحقق يثبت مطابقة الأرشيف والملفين مع بصمات المشروع، ثم تطابق السجلات مع locators وبصمات المقاطع الحالية في Cloud. لا يثبت وحده سلامة أي كتابة مستقبلية؛ التقرير Dry Run فقط.",
              "المصدر الأولي في المستودع هو release asset v0.1.0؛ SHA الوسم الكامل المثبت عبر `git ls-remote` هو `ffffa854216bf2d0e34d20cdf5c6497f2deb3157`. لا تتغير بصمات الكود المثبتة.", "",
              "## Read-Only", "",
              "طلبات Supabase كانت GET فقط. لم تُنفذ INSERT أو UPDATE أو DELETE أو UPSERT؛ لم تُعدل المقاطع أو locators أو metadata أو الحالات أو المخطط. **Cloud لم تتغير.**", ""]
    REPORT_PATH.parent.mkdir(parents=True, exist_ok=True)
    REPORT_PATH.write_text("\n".join(lines), encoding="utf-8")
    print(f"archive_sha256={archive_sha}")
    print(f"bukhari_file_sha256={bukhari_gzip_sha} records={len(bukhari.records)}")
    print(f"muslim_file_sha256={muslim_gzip_sha} records={len(muslim.records)} manifest_sha256={muslim.manifest_sha256}")
    for collection in ("bukhari", "muslim"):
        row = cloud[collection]
        print(f"{collection}: cloud={row.get('cloud_passages')} exact_match={row.get('status')} unique_candidates={row.get('unique_number_candidates')} safe_missing={row.get('safe_metadata_rows_missing')}")
    print(f"Report: {REPORT_PATH}")
    print("Cloud writes: none")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
