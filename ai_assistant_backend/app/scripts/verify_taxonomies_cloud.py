from __future__ import annotations

from collections import Counter, defaultdict
from datetime import datetime, timezone
import os
from pathlib import Path
import sys
from typing import Any
from urllib.parse import urlparse

from app.knowledge.ingestion.supabase_rest import SupabaseKnowledgeRepository


BACKEND_ROOT = Path(__file__).resolve().parents[2]
REPORT_PATH = BACKEND_ROOT.parent / "reports" / "knowledge_library_audit" / "taxonomy_cloud_verification.md"
PAGE_SIZE = 1000


def read_all(repo: SupabaseKnowledgeRepository, table: str, select: str, order: str) -> list[dict[str, Any]]:
    rows: list[dict[str, Any]] = []
    offset = 0
    while True:
        page = repo._request("GET", table, params={
            "select": select,
            "order": order,
            "limit": str(PAGE_SIZE),
            "offset": str(offset),
        })
        rows.extend(page)
        if len(page) < PAGE_SIZE:
            return rows
        offset += len(page)


def md_cell(value: Any) -> str:
    return str(value if value is not None else "(NULL)").replace("|", "\\|").replace("\r", " ").replace("\n", " ")


def main() -> int:
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8")
    from dotenv import load_dotenv

    load_dotenv(BACKEND_ROOT / ".env")
    url = os.getenv("SUPABASE_URL", "")
    secret_key = os.getenv("SUPABASE_SECRET_KEY", "")
    host = urlparse(url).hostname if url else None
    if not host or not secret_key:
        print("Cloud verification requires project SUPABASE_URL and SUPABASE_SECRET_KEY in the environment.", file=sys.stderr)
        return 2

    repo = SupabaseKnowledgeRepository(
        supabase_url=url,
        secret_key=secret_key,
        timeout_seconds=90,
    )
    try:
        taxonomies = read_all(repo, "taxonomies", "id,code,label,parent_id", "id.asc")
        print(f"Read knowledge.taxonomies: {len(taxonomies)} rows", flush=True)
        links = read_all(repo, "passage_taxonomies", "passage_id,taxonomy_id", "passage_id.asc,taxonomy_id.asc")
        print(f"Read knowledge.passage_taxonomies: {len(links)} rows", flush=True)
        passages = read_all(repo, "source_passages", "id,source_edition_id,passage_key", "id.asc")
        print(f"Read knowledge.source_passages identifiers: {len(passages)} rows", flush=True)
        editions = read_all(repo, "source_editions", "id,source_work_id,edition_key,edition_title", "id.asc")
        print(f"Read knowledge.source_editions: {len(editions)} rows", flush=True)
        works = read_all(repo, "source_works", "id,title,work_type", "id.asc")
        print(f"Read knowledge.source_works: {len(works)} rows", flush=True)
    except Exception as exc:
        print(f"Read-only taxonomy verification failed ({type(exc).__name__}); no database changes were made.", file=sys.stderr)
        return 3
    finally:
        repo.close()

    taxonomy_by_id = {row["id"]: row for row in taxonomies}
    passage_by_id = {row["id"]: row for row in passages}
    edition_by_id = {row["id"]: row for row in editions}
    work_by_id = {row["id"]: row for row in works}
    duplicate_taxonomy_ids = {value: n for value, n in Counter(row.get("id") for row in taxonomies).items() if n > 1}
    duplicate_passage_ids = {value: n for value, n in Counter(row.get("id") for row in passages).items() if n > 1}
    duplicate_codes = {code: n for code, n in Counter(row.get("code") for row in taxonomies).items() if n > 1}
    duplicate_links = {pair: n for pair, n in Counter((row.get("passage_id"), row.get("taxonomy_id")) for row in links).items() if n > 1}
    orphan_taxonomy = [row for row in links if row.get("taxonomy_id") not in taxonomy_by_id]
    orphan_passage = [row for row in links if row.get("passage_id") not in passage_by_id]
    bad_parents = [row for row in taxonomies if row.get("parent_id") is not None and row.get("parent_id") not in taxonomy_by_id]
    direct_self_parents = [row for row in taxonomies if row.get("parent_id") == row.get("id")]
    unlinked_work_or_edition = []
    counts_by_taxonomy: Counter[str] = Counter()
    counts_by_edition: Counter[tuple[str, str]] = Counter()
    counts_by_work: Counter[tuple[str, str]] = Counter()
    for link in links:
        tax_id = link.get("taxonomy_id")
        passage = passage_by_id.get(link.get("passage_id"))
        if passage is None:
            continue
        edition = edition_by_id.get(passage.get("source_edition_id"))
        if edition is None:
            unlinked_work_or_edition.append({"link": link, "passage": passage, "reason": "passage has no readable edition"})
            continue
        work = work_by_id.get(edition.get("source_work_id"))
        if work is None:
            unlinked_work_or_edition.append({"link": link, "passage": passage, "edition": edition, "reason": "edition has no readable work"})
            continue
        counts_by_taxonomy[str(tax_id)] += 1
        counts_by_edition[(str(tax_id), str(edition.get("edition_key")))] += 1
        counts_by_work[(str(tax_id), str(work.get("title")))] += 1

    lines = [
        "# التحقق السحابي من التصنيفات وروابط المقاطع",
        "",
        f"تاريخ التحقق UTC: {datetime.now(timezone.utc).isoformat()}",
        f"مشروع Supabase المستهدف (hostname): `{host}`.",
        "",
        "## نطاق القراءة",
        "",
        "استخدمت الأداة مفتاح Supabase السري من بيئة الخادم وطلبات PostgREST من نوع GET فقط، مع ترقيم صفحات. قرأت `taxonomies` و`passage_taxonomies` بالكامل، ثم قرأت معرفات `source_passages` والطبعات والأعمال اللازمة لفحص جميع الروابط وتتبعها.",
        "",
        "| الجدول | عدد الصفوف المقروءة |",
        "|---|---:|",
        f"| `knowledge.taxonomies` | {len(taxonomies):,} |",
        f"| `knowledge.passage_taxonomies` | {len(links):,} |",
        f"| `knowledge.source_passages` (معرفات فقط) | {len(passages):,} |",
        f"| `knowledge.source_editions` | {len(editions):,} |",
        f"| `knowledge.source_works` | {len(works):,} |",
        "",
        "## نتائج سلامة الروابط",
        "",
        f"- روابط تشير إلى `taxonomy_id` غير موجود: **{len(orphan_taxonomy)}**.",
        f"- روابط تشير إلى `passage_id` غير موجود: **{len(orphan_passage)}**.",
        f"- أزواج `(passage_id, taxonomy_id)` المكررة: **{len(duplicate_links)} مجموعة**، وبإجمالي **{sum(n - 1 for n in duplicate_links.values())}** سجل زائد.",
        f"- معرفات taxonomy مكررة: **{len(duplicate_taxonomy_ids)}**؛ معرفات passage مكررة: **{len(duplicate_passage_ids)}**.",
        f"- أكواد تصنيف مكررة: **{len(duplicate_codes)}**.",
        f"- عقد لها parent غير موجود: **{len(bad_parents)}**؛ علاقات parent ذاتية: **{len(direct_self_parents)}**.",
        f"- روابط تعذر تتبعها عبر passage→edition→work: **{len(unlinked_work_or_edition)}**.",
        "",
        "المخطط المحلي في `20261205000100_knowledge_library.sql` يعرّف المفتاح الأساسي لـ`passage_taxonomies` على الزوج `(passage_id, taxonomy_id)`، ويعرّف مفاتيحًا أجنبية إلى جدولي المقاطع والتصنيفات. فُحصت الازدواجية والروابط على كامل الصفوف المقروءة مباشرةً، لا بالاعتماد على نجاح القيد وحده. لم تُقرأ قيود `pg_catalog` الحية عبر PostgREST في هذا التحقق.",
        "",
        "## علاقة التصنيفات بالأعمال والطبعات",
        "",
        "لا يوجد FK مباشر من taxonomy إلى work أو edition في المخطط المحلي؛ العلاقة ممثلة عبر `passage_taxonomies.passage_id` ثم `source_passages.source_edition_id` ثم `source_editions.source_work_id`. تم تتبعها لهذا التقرير.",
        "",
        "| Taxonomy code | Label | عدد روابط المقاطع | عدد الأعمال | عدد الطبعات |",
        "|---|---|---:|---:|---:|",
    ]
    work_counts_by_taxonomy = Counter(tax_id for tax_id, _ in counts_by_work)
    edition_counts_by_taxonomy = Counter(tax_id for tax_id, _ in counts_by_edition)
    for row in sorted(taxonomies, key=lambda r: str(r.get("code"))):
        tax_id = str(row.get("id"))
        lines.append(
            f"| {md_cell(row.get('code'))} | {md_cell(row.get('label'))} | {counts_by_taxonomy.get(tax_id, 0):,} | "
            f"{work_counts_by_taxonomy.get(tax_id, 0):,} | {edition_counts_by_taxonomy.get(tax_id, 0):,} |"
        )
    if not taxonomies:
        lines.append("| (no taxonomy rows) | | 0 | 0 | 0 |")

    def append_issues(title: str, issues: list[dict[str, Any]], kind: str) -> None:
        lines.extend(["", f"## {title}", ""])
        if not issues:
            lines.append("لا توجد مخالفات من هذا النوع في الصفوف المقروءة.")
            return
        if kind == "link":
            lines.extend(["| passage_id | taxonomy_id | passage_key (إن توفر) |", "|---|---|---|"])
            for row in issues:
                passage = passage_by_id.get(row.get("passage_id"), {})
                lines.append(f"| `{row.get('passage_id')}` | `{row.get('taxonomy_id')}` | {md_cell(passage.get('passage_key'))} |")
        elif kind == "duplicate":
            lines.extend(["| passage_id | taxonomy_id | تكرارات الزوج |", "|---|---|---:|"])
            for (passage_id, taxonomy_id), n in sorted(duplicate_links.items()):
                lines.append(f"| `{passage_id}` | `{taxonomy_id}` | {n} |")
        elif kind == "parent":
            lines.extend(["| taxonomy_id | code | parent_id |", "|---|---|---|"])
            for row in issues:
                lines.append(f"| `{row.get('id')}` | {md_cell(row.get('code'))} | `{row.get('parent_id')}` |")

    append_issues("روابط taxonomy_id اليتيمة", orphan_taxonomy, "link")
    append_issues("روابط passage_id اليتيمة", orphan_passage, "link")
    append_issues("أزواج الروابط المكررة", list(duplicate_links), "duplicate")
    append_issues("مراجع parent غير الصالحة", bad_parents + direct_self_parents, "parent")
    lines.extend(["", "## أكواد التصنيف المكررة", ""])
    if not duplicate_codes:
        lines.append("لا توجد أكواد مكررة في الصفوف المقروءة.")
    else:
        lines.extend(["| code | count |", "|---|---:|"])
        lines.extend(f"| {md_cell(code)} | {n} |" for code, n in sorted(duplicate_codes.items()))
    lines.extend(["", "## روابط تعذر تتبعها إلى العمل والطبعة", ""])
    if not unlinked_work_or_edition:
        lines.append("كل الروابط ذات passage موجود أمكن تتبعها إلى edition ثم work.")
    else:
        lines.extend(["| passage_id | passage_key | edition_id | reason |", "|---|---|---|---|"])
        for item in unlinked_work_or_edition:
            link = item["link"]
            passage = item["passage"]
            edition = item.get("edition") or {}
            lines.append(f"| `{link.get('passage_id')}` | {md_cell(passage.get('passage_key'))} | `{passage.get('source_edition_id')}` | {md_cell(item['reason'])} |")

    lines += [
        "",
        "## حدود التحقق",
        "",
        "- جميع أعداد الصفوف وفحوص المفاتيح أعلاه ناتجة عن قراءة Cloud الفعلية. لم تُقرأ `original_text` ولم تُطبع محتويات المقاطع.",
        "- فحص تكرار أزواج الروابط مستقل عن القيد الحي. يعلن migration المحلي مفتاحًا أساسيًا للزوج، لكن قراءة تعريف القيد المنشور من `pg_catalog` غير مشمولة هنا.",
        "- إذا أعادت أي قراءة خطأً، تتوقف الأداة ولا تنشئ تقرير نجاح جزئي.",
        "",
        "## تأكيد Read-Only",
        "",
        "نفذت الأداة GET فقط. لم تنفذ INSERT أو UPDATE أو DELETE أو UPSERT أو RPC، ولم تُعدّل schema أو صلاحيات أو سياسات. لا تغييرات على Cloud.",
        "",
    ]
    REPORT_PATH.parent.mkdir(parents=True, exist_ok=True)
    REPORT_PATH.write_text("\n".join(lines), encoding="utf-8")
    print(f"Read-only verification complete; report: {REPORT_PATH}")
    print(f"taxonomies={len(taxonomies)} links={len(links)} orphan_taxonomy={len(orphan_taxonomy)} orphan_passage={len(orphan_passage)} duplicate_pairs={len(duplicate_links)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
