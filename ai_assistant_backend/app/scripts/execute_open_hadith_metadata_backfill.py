from __future__ import annotations

from app.infrastructure.secret_safety import safe_error_message

from collections import Counter
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import sys
from urllib.parse import urlparse

from app.knowledge.ingestion.open_hadith_bukhari import (
    EXPECTED_ARCHIVE_SHA256 as BUKHARI_ARCHIVE_SHA,
    EXPECTED_DATA_SHA256 as BUKHARI_DATA_SHA,
    parse_release_bytes as parse_bukhari,
)
from app.knowledge.ingestion.open_hadith_muslim import (
    EXPECTED_ARCHIVE_SHA256 as MUSLIM_ARCHIVE_SHA,
    EXPECTED_DATA_SHA256 as MUSLIM_DATA_SHA,
    EXPECTED_MANIFEST_SHA256 as MUSLIM_MANIFEST_SHA,
    parse_release_bytes as parse_muslim,
)
from app.knowledge.ingestion.supabase_rest import SupabaseImportError, SupabaseKnowledgeRepository
from app.scripts.verify_open_hadith_data_cloud import (
    BUKHARI_EDITION_KEY,
    BUKHARI_PATH,
    EXTRACTED_DIR,
    MUSLIM_EDITION_KEY,
    MUSLIM_NUMBERING_SCHEME,
    MUSLIM_PATH,
    PAGE_SIZE,
    REPORT_PATH as SOURCE_VERIFICATION_REPORT,
    SOURCE_DIR,
    expected_metadata,
    read_all,
    sha256,
)


BACKEND_ROOT = Path(__file__).resolve().parents[2]
PROJECT_ROOT = BACKEND_ROOT.parent
ARCHIVE_PATH = SOURCE_DIR / "open-hadith-data-0.1.0.zip"
REPORT = PROJECT_ROOT / "reports" / "knowledge_library_audit" / "hadith_metadata_backfill_execution.md"
EXPECTED_CLOUD_HOST = "lscfoklywbsypngrjkkn.supabase.co"
WRITE_BATCH_SIZE = 200
PASSAGE_FIELDS = ("passage_type", "numbering_scheme", "hadith_number", "alternate_numbers",
                  "book_reference", "chapter_reference", "narrator_text")


def canonical_digest(rows: list[dict]) -> str:
    payload = json.dumps(rows, ensure_ascii=False, sort_keys=True, separators=(",", ":")).encode("utf-8")
    return hashlib.sha256(payload).hexdigest()


def build_payloads(collection: str, records: tuple, edition_id: str,
                   passage_by_key: dict[str, dict]) -> list[dict]:
    _unused, candidate_by_key = expected_metadata(collection, records)
    payloads: list[dict] = []
    for record in records:
        metadata = candidate_by_key.get(record.passage_key)
        if metadata is None:
            continue
        passage = passage_by_key.get(record.passage_key)
        if passage is None:
            raise RuntimeError(f"Candidate source passage is missing in Cloud: {record.passage_key}")
        payloads.append({
            "passage_id": str(passage["id"]),
            "source_edition_id": edition_id,
            "passage_type": "hadith",
            "numbering_scheme": metadata["numbering_scheme"],
            "hadith_number": metadata["hadith_number"],
            "alternate_numbers": [],
            "book_reference": metadata["book_reference"],
            "chapter_reference": metadata["chapter_reference"],
            # Source exposes narrator IDs/arrays, not literal narrator_text strings.
            "narrator_text": None,
        })
    return payloads


def row_matches(actual: dict, expected: dict) -> bool:
    return all(actual.get(field) == expected.get(field)
               for field in ("passage_id", "source_edition_id", *PASSAGE_FIELDS))


def check_batch(repo: SupabaseKnowledgeRepository, edition_id: str,
                batch: list[dict]) -> list[dict]:
    ids = [row["passage_id"] for row in batch]
    rows = repo._request("GET", "hadith_metadata", params={
        "select": "passage_id,source_edition_id,passage_type,numbering_scheme,hadith_number,alternate_numbers,book_reference,chapter_reference,narrator_text",
        "source_edition_id": f"eq.{edition_id}",
        "passage_id": "in.(" + ",".join(ids) + ")",
        "order": "passage_id.asc",
        "limit": str(len(batch) + 1),
    })
    by_id = {str(row.get("passage_id")): row for row in rows}
    expected = {row["passage_id"]: row for row in batch}
    if len(by_id) != len(rows) or set(by_id) != set(expected):
        raise RuntimeError("Batch readback returned missing, extra, or duplicate passage_id values.")
    mismatches = [pid for pid in expected if not row_matches(by_id[pid], expected[pid])]
    if mismatches:
        raise RuntimeError(f"Batch readback differs from expected source metadata for {len(mismatches)} passage(s).")
    return rows


def render_report(state: dict) -> None:
    lines = [
        "# تنفيذ Backfill لـ `hadith_metadata` للبخاري ومسلم", "",
        f"وقت التنفيذ UTC: {state['timestamp']}",
        f"وجهة Supabase: `{state.get('cloud_host')}`.",
        f"الحالة: **{state['status']}**. كل كتابة — إن وجدت — كانت إلى `knowledge.hadith_metadata` فقط.", "",
        "## فحوص ما قبل الإدخال", "",
        f"- ZIP SHA-256: `{state.get('archive_sha256')}`؛ المتوقع `{BUKHARI_ARCHIVE_SHA}`؛ مطابق: `{state.get('archive_ok')}`.",
        f"- بصمة JSONL للبخاري: `{state.get('bukhari_sha256')}`؛ المتوقع `{BUKHARI_DATA_SHA}`؛ السجلات {state.get('bukhari_source_count')}.",
        f"- بصمة JSONL لمسلم: `{state.get('muslim_sha256')}`؛ المتوقع `{MUSLIM_DATA_SHA}`؛ السجلات {state.get('muslim_source_count')}؛ manifest `{state.get('muslim_manifest_sha256')}` مطابق: `{state.get('muslim_manifest_ok')}`.",
        f"- المصدر والمقاطع: {state.get('bukhari_passage_match_count')} / 7,481 للبخاري و{state.get('muslim_passage_match_count')} / 7,733 لمسلم مطابقة تمامًا للمفتاح والنوع والـlocator وبصمة المحتوى.",
        f"- metadata قبل الإدخال: البخاري {state.get('bukhari_metadata_before')}؛ مسلم {state.get('muslim_metadata_before')}.",
        "- القيود المنشورة التي أكدتها نتيجة Supabase SQL Editor المقدمة: PK على `passage_id`؛ FK مركب إلى المقطع والنوع والطبعة؛ والفهرس الجزئي الفريد `(source_edition_id, COALESCE(numbering_scheme,''), hadith_number)` عندما يكون الرقم غير NULL.", "",
        "## نتيجة كل طبعة", "",
        "| المصدر | المرشحون الفريدون | أضيفوا | طابقوا سابقًا/تُركوا | إجمالي metadata بعد التنفيذ | بلا رقم فريد لم تُنشأ لها metadata مرقمة | الحالة |",
        "|---|---:|---:|---:|---:|---:|---|",
    ]
    for key, label in (("bukhari", "صحيح البخاري"), ("muslim", "صحيح مسلم")):
        row = state.get(key, {})
        lines.append(f"| {label} | {row.get('candidate_count',0)} | {row.get('inserted',0)} | {row.get('skipped_matching',0)} | {row.get('metadata_after',0)} | {row.get('not_numbered',0)} | {row.get('status','غير مكتمل')} |")
    lines += ["", "## التحقق بعد الكتابة", "",
              f"- metadata بعد الإدخال: البخاري {state.get('bukhari_metadata_after')}، مسلم {state.get('muslim_metadata_after')}؛ المستهدفان 7,375 و114.",
              f"- المعرّفات المكررة أو اليتيمة أو الصفوف غير المطابقة في readback: {state.get('readback_issues',0)}.",
              f"- بصمة صفوف `source_passages` قبل/بعد ثابتة: `{state.get('source_passages_unchanged')}`؛ لم يُرسل أي طلب كتابة إلى جداول أخرى.",
              f"- أرقام مكررة أو غير مرقمة مستبعدة من `hadith_number`: البخاري {state.get('bukhari',{}).get('not_numbered',106)}؛ مسلم {state.get('muslim',{}).get('not_numbered',7619)}.", "",
              "## أخطاء وسجلات متروكة", "",
              state.get("error") or "لا أخطاء. السجلات ذات الأرقام المكررة أو غير الموجودة في المصدر بقيت دون metadata مرقمة.", "",
              "## حدود الكتابة", "",
              "لم يُعدّل أو يُحذف أي صف قائم. استخدم الإدخال `ON CONFLICT (passage_id) DO NOTHING` فقط، ثم قورئت كل دفعة وطوبقت حقولها مع payload المصدر. لم يُكتب narrator لأن المصدر يحفظه كقائمة/معرّفات لا كسلسلة narrator نصية حرفية.", "",
              "## تأكيد", "",
              f"Cloud write requests إلى جداول غير `knowledge.hadith_metadata`: **0**. الحالة النهائية: **{state['status']}**.", ""]
    REPORT.parent.mkdir(parents=True, exist_ok=True)
    REPORT.write_text("\n".join(lines), encoding="utf-8")


def main() -> int:
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8")
    state = {"timestamp": datetime.now(timezone.utc).isoformat(), "status": "preflight", "readback_issues": 0}
    repo: SupabaseKnowledgeRepository | None = None
    try:
        if not ARCHIVE_PATH.is_file():
            raise RuntimeError("Pinned Open Hadith Data archive is missing locally.")
        archive = ARCHIVE_PATH.read_bytes()
        state["archive_sha256"] = sha256(archive)
        state["archive_ok"] = state["archive_sha256"] == BUKHARI_ARCHIVE_SHA == MUSLIM_ARCHIVE_SHA
        if not state["archive_ok"]:
            raise RuntimeError("Pinned release archive SHA-256 mismatch; stopped before any Cloud write.")
        bukhari = parse_bukhari(archive)
        muslim = parse_muslim(archive)
        state.update({
            "bukhari_sha256": bukhari.data_sha256, "bukhari_source_count": len(bukhari.records),
            "muslim_sha256": muslim.data_sha256, "muslim_source_count": len(muslim.records),
            "muslim_manifest_sha256": muslim.manifest_sha256,
            "muslim_manifest_ok": muslim.manifest_sha256 == MUSLIM_MANIFEST_SHA,
        })
        if (bukhari.data_sha256 != BUKHARI_DATA_SHA or len(bukhari.records) != 7481
                or muslim.data_sha256 != MUSLIM_DATA_SHA or len(muslim.records) != 7733
                or not state["muslim_manifest_ok"]):
            raise RuntimeError("Pinned source file hash, manifest, or source record count differs.")

        from dotenv import load_dotenv
        load_dotenv(BACKEND_ROOT / ".env")
        url = os.getenv("SUPABASE_URL", "")
        secret_key = os.getenv("SUPABASE_SECRET_KEY", "")
        host = urlparse(url).hostname if url else None
        state["cloud_host"] = host
        if host != EXPECTED_CLOUD_HOST:
            raise RuntimeError("SUPABASE_URL host does not match the verified target project; stopped before write.")
        repo = SupabaseKnowledgeRepository(supabase_url=url, secret_key=secret_key, timeout_seconds=120)

        prepared: dict[str, dict] = {}
        for collection, records, edition_key, expected_checksum in (
            ("bukhari", bukhari.records, BUKHARI_EDITION_KEY, BUKHARI_DATA_SHA),
            ("muslim", muslim.records, MUSLIM_EDITION_KEY, MUSLIM_DATA_SHA),
        ):
            editions = read_all(repo, "source_editions", "id,edition_key,content_checksum", "id.asc",
                                edition_key=f"eq.{edition_key}")
            if len(editions) != 1 or editions[0].get("content_checksum") != expected_checksum:
                raise RuntimeError(f"{collection}: Cloud edition missing/ambiguous or source checksum changed.")
            edition_id = str(editions[0]["id"])
            passages = read_all(repo, "source_passages", "id,source_edition_id,passage_key,passage_type,locator,content_sha256",
                                "passage_key.asc", source_edition_id=f"eq.{edition_id}")
            source_by_key = {r.passage_key: r for r in records}
            cloud_by_key = {str(r.get("passage_key")): r for r in passages}
            if len(source_by_key) != len(records) or len(cloud_by_key) != len(passages):
                raise RuntimeError(f"{collection}: duplicate source or Cloud passage keys detected.")
            if set(source_by_key) != set(cloud_by_key):
                raise RuntimeError(f"{collection}: source and Cloud passage key sets differ.")
            mismatches = []
            for passage_key, source in source_by_key.items():
                cloud = cloud_by_key[passage_key]
                if (cloud.get("source_edition_id") != edition_id or cloud.get("passage_type") != "hadith"
                        or cloud.get("locator") != source.locator
                        or cloud.get("content_sha256") != source.content_sha256):
                    mismatches.append(passage_key)
            if mismatches:
                raise RuntimeError(f"{collection}: {len(mismatches)} passage locator/type/hash mismatch(es); stopped before writing.")
            state[f"{collection}_passage_match_count"] = len(passages)
            passage_digest_rows = [{k: row.get(k) for k in ("id", "source_edition_id", "passage_key", "passage_type", "locator", "content_sha256")}
                                   for row in passages]
            passage_digest_rows.sort(key=lambda r: r["passage_key"])
            metadata_rows = read_all(repo, "hadith_metadata",
                                     "passage_id,source_edition_id,passage_type,numbering_scheme,hadith_number,alternate_numbers,book_reference,chapter_reference,narrator_text",
                                     "passage_id.asc", source_edition_id=f"eq.{edition_id}")
            state[f"{collection}_metadata_before"] = len(metadata_rows)
            payloads = build_payloads(collection, records, edition_id, cloud_by_key)
            number_keys = [(row["source_edition_id"], row["numbering_scheme"] or "", row["hadith_number"])
                           for row in payloads]
            if len(number_keys) != len(set(number_keys)):
                raise RuntimeError(f"{collection}: duplicate proposed values would violate the verified edition/number unique index.")
            expected_by_id = {row["passage_id"]: row for row in payloads}
            existing_by_id = {str(row.get("passage_id")): row for row in metadata_rows}
            if len(existing_by_id) != len(metadata_rows):
                raise RuntimeError(f"{collection}: duplicate existing passage_id values detected.")
            unexpected_ids = set(existing_by_id) - set(expected_by_id)
            mismatched_ids = [pid for pid, row in existing_by_id.items()
                              if pid in expected_by_id and not row_matches(row, expected_by_id[pid])]
            if unexpected_ids or mismatched_ids:
                raise RuntimeError(
                    f"{collection}: existing metadata conflicts with pinned source "
                    f"(unexpected={len(unexpected_ids)}, mismatched={len(mismatched_ids)}); stopped before writing."
                )
            missing_payloads = [row for row in payloads if row["passage_id"] not in existing_by_id]
            prepared[collection] = {
                "edition_id": edition_id, "payloads": missing_payloads,
                "expected_by_id": expected_by_id,
                "passage_digest": canonical_digest(passage_digest_rows),
                "not_numbered": len(records) - len(payloads),
                "candidate_count": len(payloads), "inserted": 0,
                "skipped_matching": len(existing_by_id),
                "status": "preflight_passed",
            }
        if prepared["bukhari"]["candidate_count"] != 7375 or prepared["muslim"]["candidate_count"] != 114:
            raise RuntimeError("Unique-number candidate counts differ from the approved Dry Run (7,375 and 114).")

        # Writes begin only after all source files, both editions, all passages,
        # both empty target sets, and both unique-number payloads pass preflight.
        state["status"] = "writing"
        for collection in ("bukhari", "muslim"):
            item = prepared[collection]
            edition_id = item["edition_id"]
            payloads = item["payloads"]
            for batch_number, start in enumerate(range(0, len(payloads), WRITE_BATCH_SIZE), start=1):
                batch = payloads[start:start + WRITE_BATCH_SIZE]
                batch_ids = {row["passage_id"] for row in batch}
                try:
                    saved = repo._request(
                        "POST", "hadith_metadata?on_conflict=passage_id",
                        json_body=batch,
                        prefer="resolution=ignore-duplicates,return=representation",
                    )
                    saved_by_id = {str(row.get("passage_id")): row for row in saved}
                    if len(saved_by_id) != len(saved) or not set(saved_by_id).issubset(batch_ids):
                        raise RuntimeError(f"{collection} batch {batch_number}: insert response had duplicate/unexpected ids.")
                    for passage_id, actual in saved_by_id.items():
                        if not row_matches(actual, item["expected_by_id"][passage_id]):
                            raise RuntimeError(f"{collection} batch {batch_number}: insert response differs from source payload.")
                    verified = check_batch(repo, edition_id, batch)
                    item["inserted"] += len(saved_by_id)
                    item["skipped_matching"] += len(batch) - len(saved_by_id)
                    item["last_verified_batch"] = batch_number
                    item["last_verified_batch_rows"] = len(verified)
                except Exception as exc:
                    state["status"] = "partial" if sum(v["inserted"] for v in prepared.values()) else "failed"
                    state["error"] = (f"Stopped at {collection} batch {batch_number}; prior confirmed inserted rows remain. "
                                       f"{type(exc).__name__}: {safe_error_message(exc)}")
                    item["status"] = "stopped_at_batch"
                    raise
            item["status"] = "written_and_batch_verified"

        state["readback_issues"] = 0
        for collection in ("bukhari", "muslim"):
            item = prepared[collection]
            edition_id = item["edition_id"]
            final_rows = read_all(repo, "hadith_metadata",
                                  "passage_id,source_edition_id,passage_type,numbering_scheme,hadith_number,alternate_numbers,book_reference,chapter_reference,narrator_text",
                                  "passage_id.asc", source_edition_id=f"eq.{edition_id}")
            final_by_id = {str(row.get("passage_id")): row for row in final_rows}
            expected_by_id = item["expected_by_id"]
            if len(final_by_id) != len(final_rows) or set(final_by_id) != set(expected_by_id):
                raise RuntimeError(f"{collection}: final metadata id set differs from the complete unique-number candidate set.")
            conflicts = [pid for pid, expected in expected_by_id.items()
                         if not row_matches(final_by_id[pid], expected)]
            if conflicts:
                raise RuntimeError(f"{collection}: final metadata has {len(conflicts)} source mismatches.")
            item["metadata_after"] = len(final_rows)
            item["status"] = "verified"
            state[f"{collection}_metadata_after"] = len(final_rows)

            # Re-read all passages and verify their exact immutable-field digest.
            passages_after = read_all(repo, "source_passages",
                                      "id,source_edition_id,passage_key,passage_type,locator,content_sha256",
                                      "passage_key.asc", source_edition_id=f"eq.{edition_id}")
            passage_digest_rows_after = [{k: row.get(k) for k in ("id", "source_edition_id", "passage_key", "passage_type", "locator", "content_sha256")}
                                         for row in passages_after]
            passage_digest_rows_after.sort(key=lambda r: r["passage_key"])
            if canonical_digest(passage_digest_rows_after) != item["passage_digest"]:
                state["readback_issues"] += 1
                raise RuntimeError(f"{collection}: source_passages changed during backfill; investigate immediately.")
            state[f"{collection}_passages_unchanged"] = True
        state["source_passages_unchanged"] = all(state.get(f"{c}_passages_unchanged") for c in ("bukhari", "muslim"))
        state["status"] = "completed_verified"
        state.update(prepared)
    except Exception as exc:
        inserted_so_far = sum(
            int(value.get("inserted", 0))
            for value in locals().get("prepared", {}).values()
        )
        if state.get("status") not in {"partial", "failed"}:
            state["status"] = "partial" if inserted_so_far else "failed_before_write"
        state.setdefault("error", f"{type(exc).__name__}: {safe_error_message(exc)}")
        if "prepared" in locals():
            state.update(prepared)
    finally:
        if repo is not None:
            repo.close()
    render_report(state)
    for collection in ("bukhari", "muslim"):
        row = state.get(collection, {})
        print(f"{collection}: status={row.get('status')} candidates={row.get('candidate_count',0)} inserted={row.get('inserted',0)} skipped_matching={row.get('skipped_matching',0)} metadata_after={row.get('metadata_after','not verified')}")
    print(f"status={state['status']}")
    if state.get("error"):
        print(f"error={state['error']}")
    print(f"report={REPORT}")
    print("Cloud writes were restricted to knowledge.hadith_metadata POST batches.")
    return 0 if state["status"] == "completed_verified" else 2


if __name__ == "__main__":
    raise SystemExit(main())
