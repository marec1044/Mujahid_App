from __future__ import annotations

from collections import Counter, defaultdict
from datetime import datetime, timezone
import json
import os
from pathlib import Path
import sys
from urllib.parse import urlparse

from app.knowledge.ingestion.open_hadith_bukhari import (
    DATA_PATH as BUKHARI_DATA_PATH,
    EXPECTED_ARCHIVE_SHA256 as BUKHARI_ARCHIVE_SHA,
    EXPECTED_DATA_SHA256 as BUKHARI_DATA_SHA,
)
from app.knowledge.ingestion.open_hadith_muslim import (
    DATA_PATH as MUSLIM_DATA_PATH,
    EXPECTED_ARCHIVE_SHA256 as MUSLIM_ARCHIVE_SHA,
    EXPECTED_DATA_SHA256 as MUSLIM_DATA_SHA,
    EXPECTED_MANIFEST_SHA256 as MUSLIM_MANIFEST_SHA,
)
from app.knowledge.ingestion.openiti_hadith_trio import (
    BOOKS as OPENITI_BOOKS,
    load_local_book,
)
from app.knowledge.ingestion.openiti_hadith_trio_repository import (
    OpenITIHadithTrioRepository,
)
from app.knowledge.ingestion.supabase_rest import SupabaseKnowledgeRepository


BACKEND_ROOT = Path(__file__).resolve().parents[2]
PROJECT_ROOT = BACKEND_ROOT.parent
OPENITI_DIR = BACKEND_ROOT / "data" / "sources" / "hadith" / "openiti_trio"
REPORT = PROJECT_ROOT / "reports" / "knowledge_library_audit" / "hadith_metadata_backfill_dry_run.md"
PAGE_SIZE = 1000


def read_all(repo: SupabaseKnowledgeRepository, table: str, select: str, **filters: str) -> list[dict]:
    result: list[dict] = []
    offset = 0
    order_by = {
        "source_editions": "id.asc",
        "source_passages": "passage_key.asc",
        "hadith_metadata": "passage_id.asc",
    }[table]
    while True:
        page = repo._request("GET", table, params={
            "select": select, "limit": str(PAGE_SIZE), "offset": str(offset),
            "order": order_by, **filters,
        })
        result.extend(page)
        if len(page) < PAGE_SIZE:
            return result
        offset += len(page)


def yaml_value(locator: dict, group: str, field: str) -> str | None:
    value = locator.get(group)
    if not isinstance(value, dict):
        return None
    item = value.get(field)
    return item if isinstance(item, str) else None


def main() -> int:
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8")
    from dotenv import load_dotenv

    load_dotenv(BACKEND_ROOT / ".env")
    url = os.getenv("SUPABASE_URL", "")
    key = os.getenv("SUPABASE_SECRET_KEY", "")
    if not url or not key or not urlparse(url).hostname:
        print("Dry Run requires project SUPABASE_URL and SUPABASE_SECRET_KEY; credentials were not displayed.", file=sys.stderr)
        return 2

    repo = SupabaseKnowledgeRepository(supabase_url=url, secret_key=key, timeout_seconds=120)
    results: dict[str, dict] = {}
    try:
        editions = read_all(repo, "source_editions",
                            "id,source_work_id,edition_key,edition_title,content_checksum,source_uri")
        by_key: dict[str, list[dict]] = defaultdict(list)
        for edition in editions:
            by_key[str(edition.get("edition_key"))].append(edition)

        for label, edition_key, expected_count, expected_data_sha, expected_archive_sha, expected_manifest_sha, data_path in (
            ("Sahih al-Bukhari", "open-hadith-data-bukhari-v0-1-0", 7481, BUKHARI_DATA_SHA,
             BUKHARI_ARCHIVE_SHA, None, BUKHARI_DATA_PATH),
            ("Sahih Muslim", "open-hadith-data-muslim-v0-1-0-shamela-711", 7733, MUSLIM_DATA_SHA,
             MUSLIM_ARCHIVE_SHA, MUSLIM_MANIFEST_SHA, MUSLIM_DATA_PATH),
        ):
            matches = by_key.get(edition_key, [])
            if len(matches) != 1:
                results[label] = {"status": "blocked", "reason": f"Cloud returned {len(matches)} matching editions; expected exactly one.",
                                  "source_archive_local": False}
                continue
            edition = matches[0]
            eid = str(edition["id"])
            passages = read_all(repo, "source_passages", "id,passage_key,passage_type,locator,content_sha256",
                                source_edition_id=f"eq.{eid}")
            metadata = read_all(repo, "hadith_metadata",
                                "passage_id,source_edition_id,passage_type,numbering_scheme,hadith_number,alternate_numbers,book_reference,chapter_reference,narrator_text",
                                source_edition_id=f"eq.{eid}")
            seen: set[str] = set()
            locator_mismatches: list[str] = []
            raw_numbers: list[str] = []
            numbered_ids: Counter[str] = Counter()
            source_info_ok = True
            for passage in passages:
                loc = passage.get("locator") or {}
                src = loc.get("source") if isinstance(loc, dict) else None
                if not isinstance(src, dict) or src.get("release") != "v0.1.0" or src.get("data_path") != data_path:
                    source_info_ok = False
                    locator_mismatches.append(str(passage.get("passage_key")))
                    continue
                expected_sha = expected_data_sha
                if src.get("data_sha256") != expected_sha:
                    source_info_ok = False
                    locator_mismatches.append(str(passage.get("passage_key")))
                if src.get("archive_sha256") not in (None, expected_archive_sha):
                    source_info_ok = False
                    locator_mismatches.append(str(passage.get("passage_key")))
                source_id = src.get("record_id")
                if not isinstance(source_id, str) or source_id in seen:
                    source_info_ok = False
                    locator_mismatches.append(str(passage.get("passage_key")))
                else:
                    seen.add(source_id)
                record = loc.get("record") if isinstance(loc, dict) else None
                if label.endswith("Bukhari"):
                    number = loc.get("number") if isinstance(loc, dict) else None
                    kitab = loc.get("kitab") if isinstance(loc, dict) else None
                    bab = loc.get("bab") if isinstance(loc, dict) else None
                    book = kitab.get("title") if isinstance(kitab, dict) else None
                    chapter = bab.get("title") if isinstance(bab, dict) else None
                    scheme = loc.get("numbering_scheme") if isinstance(loc, dict) else None
                    if not isinstance(number, int) or isinstance(number, bool) or not isinstance(book, str) or not isinstance(scheme, str):
                        source_info_ok = False
                        locator_mismatches.append(str(passage.get("passage_key")))
                        continue
                    raw_numbers.append(str(number))
                    numbered_ids[str(number)] += 1
                else:
                    record = record if isinstance(record, dict) else {}
                    number = record.get("number")
                    kitab = record.get("kitab")
                    bab = record.get("bab")
                    book = kitab.get("title") if isinstance(kitab, dict) else None
                    chapter = bab.get("title") if isinstance(bab, dict) else None
                    scheme = "open-hadith-data v0.1.0 base-edition printed number; see numbers and refs"
                    if number is not None:
                        if isinstance(number, bool) or not isinstance(number, int):
                            source_info_ok = False
                            locator_mismatches.append(str(passage.get("passage_key")))
                            continue
                        raw_numbers.append(str(number))
                        numbered_ids[str(number)] += 1

            duplicate_numbers = {n: c for n, c in numbered_ids.items() if c > 1}
            metadata_passage_ids = {str(row.get("passage_id")) for row in metadata}
            passage_ids = {str(row.get("id")) for row in passages}
            bad_metadata = [row for row in metadata if str(row.get("passage_id")) not in passage_ids]
            unique_number_count = sum(c == 1 for c in numbered_ids.values())
            file_candidates = list((BACKEND_ROOT / "data").rglob(Path(data_path).name))
            archive_candidates = list(PROJECT_ROOT.rglob("open-hadith-data-0.1.0.zip"))
            results[label] = {
                "status": "blocked" if not archive_candidates else "archive_requires_hash_verification",
                "cloud_edition_count": len(matches), "cloud_passages": len(passages), "cloud_metadata": len(metadata),
                "expected_source_records": expected_count, "cloud_source_ids": len(seen),
                "cloud_source_id_unique": len(seen) == len(passages), "source_locator_pinned_hashes_match": source_info_ok,
                "locator_mismatches": locator_mismatches[:30], "numbered_locator_rows": len(raw_numbers),
                "unique_explicit_numbers_in_cloud_locator": unique_number_count,
                "duplicate_number_values": len(duplicate_numbers),
                "rows_in_duplicate_number_groups": sum(duplicate_numbers.values()),
                "unnumbered_locator_rows": len(passages) - len(raw_numbers),
                "metadata_rows_without_unique_number": sum(duplicate_numbers.values()) + len(passages) - len(raw_numbers),
                "metadata_candidate_passage_ids_present": len(metadata_passage_ids & passage_ids),
                "metadata_orphans": len(bad_metadata), "source_archive_local": bool(archive_candidates),
                "source_archive_paths": [str(p.relative_to(PROJECT_ROOT)) for p in archive_candidates[:5]],
                "loose_data_paths": [str(p.relative_to(PROJECT_ROOT)) for p in file_candidates[:5]],
                "expected_archive_sha256": expected_archive_sha, "expected_data_sha256": expected_data_sha,
                "expected_manifest_sha256": expected_manifest_sha, "dry_run_candidates_if_archive_verified": unique_number_count,
                "block_reason": "Pinned v0.1.0 release archive/data bytes are not available locally, so source identity and rows cannot be independently revalidated; Cloud locators alone are not accepted as source proof." if not archive_candidates else None,
            }

        openiti_results: dict[str, dict] = {}
        for book in OPENITI_BOOKS:
            parsed = load_local_book(book, OPENITI_DIR)
            edition_key = f"openiti:{book.openiti_id}@{book.commit}"
            matches = by_key.get(edition_key, [])
            if len(matches) != 1:
                openiti_results[book.key] = {"status": "blocked", "reason": f"Cloud edition count {len(matches)}; expected one."}
                continue
            eid = str(matches[0]["id"])
            cloud_passages = read_all(repo, "source_passages", "id,passage_key,passage_type,original_text,locator,content_sha256",
                                      source_edition_id=f"eq.{eid}")
            cloud_by_key = {str(row.get("passage_key")): row for row in cloud_passages}
            source_by_key = {p.passage_key: p for p in parsed.passages}
            missing_keys = sorted(set(source_by_key) - set(cloud_by_key))
            extra_keys = sorted(set(cloud_by_key) - set(source_by_key))
            passage_mismatches = [key for key, source_passage in source_by_key.items()
                                  if key in cloud_by_key and (
                                      cloud_by_key[key].get("original_text") != source_passage.original_text
                                      or cloud_by_key[key].get("content_sha256") != source_passage.content_sha256
                                      or cloud_by_key[key].get("locator") != source_passage.locator
                                      or cloud_by_key[key].get("passage_type") != source_passage.passage_type)]
            cloud_metadata = read_all(repo, "hadith_metadata",
                                      "passage_id,source_edition_id,passage_type,numbering_scheme,hadith_number,alternate_numbers,book_reference,chapter_reference,narrator_text",
                                      source_edition_id=f"eq.{eid}")
            metadata_by_pid = {str(row.get("passage_id")): row for row in cloud_metadata}
            passage_by_id = {str(row.get("id")): row for row in cloud_passages}
            exp_rows = OpenITIHadithTrioRepository._hadith_metadata_rows(parsed, eid,
                        {key: str(cloud_by_key[key]["id"]) for key in source_by_key if key in cloud_by_key})
            exp_by_pid = {str(row["passage_id"]): row for row in exp_rows}
            metadata_mismatches = [pid for pid, row in metadata_by_pid.items()
                                   if pid not in exp_by_pid or any(row.get(k) != v for k, v in exp_by_pid.get(pid, {}).items())]
            missing_unique = [row for pid, row in exp_by_pid.items() if pid not in metadata_by_pid]
            successful_example = None
            if exp_by_pid and metadata_by_pid:
                for pid, expected_row in exp_by_pid.items():
                    if pid in metadata_by_pid:
                        actual_row = metadata_by_pid[pid]
                        source_passage = passage_by_id.get(pid, {})
                        successful_example = {
                            "passage_key": source_passage.get("passage_key"),
                            "passage_id": pid,
                            "source_heading_number": source_by_key.get(source_passage.get("passage_key")).hadith_number
                                if source_by_key.get(source_passage.get("passage_key")) else None,
                            "stored_hadith_number": actual_row.get("hadith_number"),
                            "stored_numbering_scheme": actual_row.get("numbering_scheme"),
                            "stored_book_reference": actual_row.get("book_reference"),
                            "stored_chapter_reference": actual_row.get("chapter_reference"),
                            "metadata_matches_source_rule": all(actual_row.get(k) == v for k, v in expected_row.items()),
                        }
                        break
            numeric = [p for p in parsed.passages if p.hadith_number is not None]
            frequencies = Counter(p.hadith_number for p in numeric)
            repeated = [p for p in numeric if frequencies[p.hadith_number] > 1]
            duplicate_groups: dict[str, list[dict]] = defaultdict(list)
            for p in repeated:
                cloud = cloud_by_key.get(p.passage_key)
                duplicate_groups[str(p.hadith_number)].append({
                    "passage_key": p.passage_key,
                    "passage_id": cloud.get("id") if cloud else None,
                    "page_markers": p.locator.get("source_page_markers", []),
                    "source_heading": p.locator.get("source_heading"),
                    "currently_has_metadata": bool(cloud and str(cloud.get("id")) in metadata_by_pid),
                })
            openiti_results[book.key] = {
                "status": "verified" if parsed.source_sha256 == book.expected_sha256 and not missing_keys and not extra_keys and not passage_mismatches and not metadata_mismatches and not missing_unique else "needs_review",
                "openiti_id": book.openiti_id, "source_sha256": parsed.source_sha256,
                "cloud_edition_id": eid, "source_passages": len(parsed.passages), "cloud_passages": len(cloud_passages),
                "source_hadith_passages": len(numeric), "expected_unique_number_metadata": len(exp_rows),
                "existing_metadata": len(cloud_metadata), "missing_unique_number_metadata": len(missing_unique),
                "source_keys_missing_in_cloud": missing_keys, "cloud_extra_keys": extra_keys,
                "passage_content_or_locator_mismatches": passage_mismatches[:30], "metadata_mismatches": metadata_mismatches[:30],
                "successful_metadata_example": successful_example,
                "repeated_number_groups": len(duplicate_groups), "passages_with_repeated_numbers": len(repeated),
                "repeated_number_groups_detail": dict(sorted(duplicate_groups.items(), key=lambda item: (len(item[1]), item[0]))),
                "all_repeated_numbers_preserved_in_locators": all(
                    cloud_by_key.get(p.passage_key, {}).get("locator", {}).get("source_hadith_number") == p.hadith_number
                    for p in repeated if p.passage_key in cloud_by_key),
                "suggested_null_number_metadata_rows": len(repeated),
                "suggested_scheme": f"OpenITI:{book.openiti_id}:source_heading_number",
                "proposal": "Optional metadata rows may reference each passage_id with hadith_number=NULL and the scheme retained; keep the repeated source number verbatim in locator. This does not violate the partial unique index on non-NULL numbers. Requires live constraint confirmation before any write; no proposal rows written.",
            }
        results["OpenITI trio"] = openiti_results
    finally:
        repo.close()

    report = {
        "generated_utc": datetime.now(timezone.utc).isoformat(),
        "cloud_host": urlparse(url).hostname,
        "mode": "read_only_dry_run",
        "cloud_writes": False,
        "open_hadith_data": {k: v for k, v in results.items() if k != "OpenITI trio"},
        "openiti_trio": results.get("OpenITI trio", {}),
    }
    REPORT.parent.mkdir(parents=True, exist_ok=True)
    lines = [
        "# Dry Run لاستكمال `hadith_metadata`", "",
        f"تاريخ الفحص UTC: {report['generated_utc']}",
        f"مضيف مشروع Cloud المقروء: `{report['cloud_host']}`.",
        "النمط: GET فقط / Dry Run؛ لم تُرسل أي كتابة إلى Cloud.", "",
        "## الخلاصة", "",
        "| المصدر | مقاطع Cloud | metadata الحالية | مرشحون مثبتون الآن | يجب أن يبقى hadith_number=NULL وفق locators | غير متحقق/محجوب | النتيجة |",
        "|---|---:|---:|---:|---:|---:|---|",
    ]
    for name in ("Sahih al-Bukhari", "Sahih Muslim"):
        row = report["open_hadith_data"].get(name, {})
        lines.append(f"| {name} | {row.get('cloud_passages','غير معلوم')} | {row.get('cloud_metadata','غير معلوم')} | 0 | {row.get('metadata_rows_without_unique_number','غير معلوم')} | {row.get('cloud_passages','غير معلوم')} | محجوب: الملف المثبت غير متاح للتحقق المستقل |")
    for key, row in report["openiti_trio"].items():
        lines.append(f"| {key} | {row.get('cloud_passages','غير معلوم')} | {row.get('existing_metadata','غير معلوم')} | {row.get('missing_unique_number_metadata',0)} | {row.get('source_hadith_passages',0)-row.get('expected_unique_number_metadata',0)} | 0 | {row.get('status')} |")
    lines += ["", "## مصدر Open Hadith Data: البخاري ومسلم", "",
              "لم يوجد ملف ZIP المثبت ولا ملفات JSONL المضغوطة في مجلد المشروع. لذلك لم يُشغّل parser للإصدار ولم تُقبل بيانات `locator` وحدها كإثبات مستقل لمصدرها. عُرضت بصمات المصدر المتوقعة والأعداد التي تظهرها locators لغرض التشخيص فقط؛ مرشحو الكتابة المؤكدة = صفر، والسجلات التي تتطلب إعادة تحقق = جميع مقاطع الطبعتين. لم يُشتق رقم من ترتيب السجلات أو من `source_id`. وبحسب ما تعرضه locators فقط، ينبغي أن تبقى أرقام 106 مقاطع بخاري مكررة و7,517 مقطع مسلم ذي رقم مكرر و102 مقطع مسلم بلا رقم في `hadith_number=NULL` إلى أن يتحقق المصدر المثبت.", "",
              "| الكتاب | الإصدار/المسار | SHA-256 المتوقع للبيانات المضغوطة | SHA-256 للأرشيف | SHA-256 للـmanifest | سجلات Cloud | أرقام فريدة ظاهرة في locators (غير معتمدة بعد) | التكرار | بلا رقم | حالة الملف المحلي |",
              "|---|---|---|---|---|---:|---:|---:|---:|---|"]
    for name, row in report["open_hadith_data"].items():
        data_path = BUKHARI_DATA_PATH if name.endswith("Bukhari") else MUSLIM_DATA_PATH
        lines.append(f"| {name} | v0.1.0 / `{data_path}` | `{row.get('expected_data_sha256')}` | `{row.get('expected_archive_sha256')}` | `{row.get('expected_manifest_sha256') or 'غير مسجل في كود هذا المستورد'}` | {row.get('cloud_passages')} | {row.get('unique_explicit_numbers_in_cloud_locator')} | {row.get('rows_in_duplicate_number_groups')} سجلًا ضمن {row.get('duplicate_number_values')} قيم | {row.get('unnumbered_locator_rows')} | {'موجود' if row.get('source_archive_local') else 'غير موجود'} |")
        lines.append("")
        lines.append(f"**{name}:** تطابق بصمات المصدر المثبتة في locators: `{row.get('source_locator_pinned_hashes_match')}`؛ عدد معرفات المصدر الفريدة: {row.get('cloud_source_ids')}؛ اختلافات locators المسجلة: {len(row.get('locator_mismatches', []))}. هذه خصائص Cloud المخزنة وليست بديلًا عن التحقق من الأرشيف الأصلي. السبب المحدد للتوقف: {row.get('block_reason')}")
    lines += ["", "### ضوابط الاستخراج المقترحة بعد توفير الأرشيف", "",
              "يجب فك الإصدار الرسمي v0.1.0 وتشغيل `parse_release_bytes` لكل مصدر، وهو يتحقق من SHA-256 للأرشيف والبيانات والـmanifest (لمسلم) ثم UTF-8 وعدد السجلات والبنية. بعد ذلك فقط تطابق كل `record_id` مع `locator.source.record_id` ومفتاح المقطع، وتقارن الرقم والكتاب والباب حرفيًا. يكون narrator فارغًا ما لم يوجد حقل صريح مطابق مباشرة. لا تستخدم ترتيب JSONL أو مصدر ID لاشتقاق رقم.", "",
              "## كتب OpenITI الثلاثة والصفوف المئة ذات الأرقام المكررة", "",
              "الملفات الثلاثة المحلية حُمّلت عبر `load_local_book`، الذي يرفض أي بصمة لا تطابق الثابت في الكود ويعيد تحليل المقاطع. فُحص تطابق كل مفتاح مقطع ونصه وبصمة محتواه وlocator مع Cloud. الأرقام المكررة تُحصى ضمن الكتاب نفسه؛ لم تُحذف أو تُدمج أو تُعدّل.", ""]
    for key, row in report["openiti_trio"].items():
        lines += [f"### {key}", "",
                  f"- OpenITI ID: `{row.get('openiti_id')}`؛ SHA-256: `{row.get('source_sha256')}`.",
                  f"- المقاطع: {row.get('source_passages')} من المصدر و{row.get('cloud_passages')} في Cloud؛ مقاطع الحديث {row.get('source_hadith_passages')}.",
                  f"- metadata الحالية: {row.get('existing_metadata')}؛ metadata ذات الرقم الفريد المتوقعة: {row.get('expected_unique_number_metadata')}؛ الناقصة: {row.get('missing_unique_number_metadata')}.",
                  f"- الصفوف في مجموعات الأرقام المكررة: {row.get('passages_with_repeated_numbers')} ضمن {row.get('repeated_number_groups')} قيمة رقمية؛ الأرقام محفوظة في locator: `{row.get('all_repeated_numbers_preserved_in_locators')}`.",
                  f"- تطابق النص/المفتاح/البصمة/locator مع Cloud: اختلافات المقاطع {len(row.get('passage_content_or_locator_mismatches', []))}؛ المفاتيح الناقصة {len(row.get('source_keys_missing_in_cloud', []))}؛ المفاتيح الزائدة {len(row.get('cloud_extra_keys', []))}؛ اختلافات metadata {len(row.get('metadata_mismatches', []))}.",
                  f"- مثال metadata مطابق: `{row.get('successful_metadata_example')}`.", "",
                  "المقاطع ذات الرقم المكرر (كاملة؛ الرقم محفوظ في المصدر/locator، دون إنشاء metadata مرقمة):", "",
                  "| hadith_number | passage_key | passage_id | page markers | metadata موجودة |",
                  "|---|---|---|---|---|"]
        for number, duplicate_rows in sorted(row.get("repeated_number_groups_detail", {}).items(), key=lambda item: int(item[0])):
            for duplicate in duplicate_rows:
                pages = ", ".join(duplicate.get("page_markers", [])) or "(لا توجد علامة صفحة في المقطع)"
                lines.append(f"| {number} | `{duplicate.get('passage_key')}` | `{duplicate.get('passage_id')}` | {pages} | {'نعم' if duplicate.get('currently_has_metadata') else 'لا'} |")
        lines += ["",
                  "مقترح بلا تنفيذ: إن كان المطلوب صف metadata لكل مقطع مكرر، يمكن تمثيل relation للمقطع عبر `passage_id` مع `hadith_number=NULL`، والإبقاء على الرقم المصدر الحرفي في locator. الفهرس الجزئي المحلي `hadith_metadata_edition_number_uq` لا يقيد القيم NULL، بينما يظل `passage_id` مفتاحًا أساسيًا وFK مركبًا إلى مقطع الحديث. هذا لا يحول الرقم المكرر إلى رقم فريد ولا ينقل قيمته إلى `hadith_number`. يجب مطابقة تعريف الفهرس الحي قبل أي كتابة؛ هذا الـDry Run لم يقرأ catalog.", ""]
    lines += ["## الأعداد المجمعة وحدود الإثبات", "",
              "- مرشحون يمكن كتابتهم بثقة في هذا التشغيل: **0**؛ لم تُكتب أو تُنشأ صفوف مرشحة.",
              "- سجلات يجب ترك رقمها NULL لغياب رقم فريد مثبت: أرقام OpenITI المكررة المذكورة أعلاه، وأي سجل مسلم بلا رقم صريح في المصدر؛ لا يُستنتج له رقم.",
              "- سجلات تعذر التحقق منها استقلاليًا: جميع مقاطع البخاري ومسلم حتى توفير الأرشيف الرسمي المطابق للبصمات. locators توفر مرجعًا تشخيصيًا فقط.",
              "- لم يُفحص أو يُعدّل `source_passages.original_text` في استعلامات Cloud لهذا التقرير؛ استُخدمت مفاتيح المقاطع والـlocators والبصمات المسجلة، مع مقارنة نصوص OpenITI الثلاثة محليًا ضد النص المخزن Cloud.",
              "- المخطط المحلي يسمح بصف metadata برقم NULL، لكن لم يتم التحقق من تعريف القيود المنشورة في Cloud لهذه المهمة.", "",
              "## الخطة التالية المقترحة", "",
              "1. توفير أرشيف Open Hadith Data الرسمي v0.1.0، ثم تشغيل parser المقيد بالبصمات والتحقق من جميع السجلات والـlocators قبل توليد أي payload.",
              "2. لأي تعارض في record ID أو number أو kitab/bab أو passage match: استبعاد السجل وتوثيقه، وعدم إجراء كتابة جماعية.",
              "3. الحفاظ على أرقام OpenITI المكررة في locator، واستخدام metadata بلا رقم فقط إذا أُقرّ هذا التمثيل وتأكد القيد الحي؛ وإلا تبقى دون صف metadata.",
              "4. بعد اعتماد Dry Run منفصل، إعداد عملية كتابة مستقلة بـINSERT-only مع `hadith_number` الفريد أو NULL، دون لمس النص أو locator أو حالات العمل.", "",
              "## تأكيد Read-Only", "",
              "كل طلبات Cloud في هذا الفحص كانت GET فقط. لم تُنفذ INSERT أو UPDATE أو DELETE أو UPSERT، ولم تُغيّر أي حالة أو مخطط أو index أو migration أو نص. **Cloud لم تتغير.**", ""]
    REPORT.write_text("\n".join(lines), encoding="utf-8")
    print(f"Cloud hostname: {urlparse(url).hostname}")
    for name, row in report["open_hadith_data"].items():
        print(f"{name}: passages={row.get('cloud_passages')} metadata={row.get('cloud_metadata')} source_archive_local={row.get('source_archive_local')} locator_unique_numbers={row.get('unique_explicit_numbers_in_cloud_locator')}")
    for name, row in report["openiti_trio"].items():
        print(f"{name}: passages={row.get('cloud_passages')} metadata={row.get('existing_metadata')} unique_candidates_missing={row.get('missing_unique_number_metadata')} duplicate_passages={row.get('passages_with_repeated_numbers')} status={row.get('status')}")
    print(f"Report: {REPORT}")
    print("Cloud write operations: none")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
