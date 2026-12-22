from __future__ import annotations

import hashlib
from html.parser import HTMLParser
import json
import re
import unicodedata
from dataclasses import dataclass
from pathlib import Path
from typing import Any


SERIES_AUTHOR = "عمر سليمان الأشقر"
STRATEGY_VERSION = "ketabonline-heading-paragraph-word-budget-v1"
DEFAULT_SOURCE_DIR = Path(__file__).resolve().parents[4] / "reports" / "aqida_source_audit" / "source_texts"
DEFAULT_RIGHTS_BASIS = DEFAULT_SOURCE_DIR.parent / "series_rights_basis.json"
TARGET_WORDS_PER_CHUNK = 220


@dataclass(frozen=True)
class BookDefinition:
    key: str
    filename: str
    title: str
    book_id: int
    publisher: str
    edition_label: str
    publication_year: int
    expected_sha256: str
    expected_records: int

    @property
    def edition_key(self) -> str:
        return f"ketabonline-{self.book_id}-{self.expected_sha256}"


BOOKS: tuple[BookDefinition, ...] = (
    BookDefinition("01_aqida_fi_allah", "01_aqida_fi_allah.json", "العقيدة في الله", 6767, "دار النفائس، الأردن", "الطبعة الثانية عشرة، 1419هـ/1999م", 1999, "1627c5c9e8fb98604126176f1745bb7ee16967aa49fd2443d04abc19b105f056", 228),
    BookDefinition("02_al_malaika", "02_al_malaika.json", "عالم الملائكة الأبرار", 7005, "مكتبة الفلاح، الكويت", "الطبعة الثالثة، 1403هـ/1983م", 1983, "80a6f2102fe6c41d090b35e428fb69ef167457390d0b979afe299f21b6a80c3d", 70),
    BookDefinition("03_al_jinn", "03_al_jinn.json", "عالم الجن والشياطين", 6964, "مكتبة الفلاح، الكويت", "الطبعة الرابعة، 1404هـ/1984م", 1984, "9ea8e8adcade7ec507a5ec12f8425ef40dc1a31012ab42cd41e8fde45c1f7a09", 144),
    BookDefinition("04_al_rusul", "04_al_rusul.json", "الرسل والرسالات", 6743, "مكتبة الفلاح ودار النفائس", "الطبعة الرابعة، 1410هـ/1989م", 1989, "4eb9322c3dd340ec4fe87b19609b68ac07ed498b4b1fc3ea55dd57991d497b0c", 218),
    BookDefinition("05_al_qiyama_al_sughra", "05_al_qiyama_al_sughra.json", "القيامة الصغرى", 6937, "دار النفائس ومكتبة الفلاح", "الطبعة الرابعة، 1411هـ/1991م", 1991, "685dd428eb05e150f53e940b9eda4b2f95c1f0f9c2d81ada3d8d5cfb213a2e65", 274),
    BookDefinition("06_al_qiyama_al_kubra", "06_al_qiyama_al_kubra.json", "القيامة الكبرى", 6959, "دار النفائس، الأردن", "الطبعة السادسة، 1415هـ/1995م", 1995, "d76472f7d5e304fc465e610185ce01567ffb85547f6e55aa271cf2e23e712e28", 260),
    BookDefinition("07_al_janna_wa_al_nar", "07_al_janna_wa_al_nar.json", "الجنة والنار", 1379, "دار النفائس، الأردن", "الطبعة السابعة، 1418هـ/1998م", 1998, "a649bfe7d2fd5a67b1fc5f9d02fa19dbfdf7f075f6f7299c039c0ca63d5a8bd6", 247),
    BookDefinition("08_al_qada_wa_al_qadar", "08_al_qada_wa_al_qadar.json", "القضاء والقدر", 6856, "دار النفائس، الأردن", "الطبعة الثالثة عشرة، 1425هـ/2005م", 2005, "cc518906a703d764443426e022e024e1bd05d0fc50f9cadf6346d026d0c8dd86", 98),
)


class AshqarSourceError(ValueError):
    """A local source file failed structural or integrity validation."""


@dataclass(frozen=True)
class SourcePage:
    passage_key: str
    external_page_id: int
    source_page_number: int
    printed_page: int | None
    part_name: str | None
    part_external_id: int | None
    ordinal: int
    original_html: str
    content_sha256: str
    locator: dict[str, Any]


@dataclass(frozen=True)
class ParsedBook:
    definition: BookDefinition
    source_path: Path
    source_uri: str
    source_sha256: str
    source_bytes: int
    retrieved_utc: str
    pages: tuple[SourcePage, ...]
    index_record_count: int


@dataclass(frozen=True)
class TextBlock:
    kind: str
    text: str
    page: SourcePage
    block_ordinal: int
    heading_path: tuple[str, ...]


@dataclass(frozen=True)
class RagSourceRef:
    passage_key: str
    external_page_id: int
    printed_page: int
    page_ordinal: int
    block_ordinal: int
    block_char_start: int
    block_char_end: int


@dataclass(frozen=True)
class RagChunk:
    chunk_key: str
    source_work_key: str
    source_edition_key: str
    ordinal: int
    heading_path: tuple[str, ...]
    text: str
    search_text: str
    content_sha256: str
    strategy_version: str
    source_refs: tuple[RagSourceRef, ...]
    oversize_block: bool = False


def _sha256(raw: bytes) -> str:
    return hashlib.sha256(raw).hexdigest()


def _title_path(record: dict[str, Any]) -> tuple[str, ...]:
    breadcrumb = record.get("breadcrumb") or []
    return tuple(
        item["title"] for item in breadcrumb
        if isinstance(item, dict) and isinstance(item.get("title"), str) and item["title"].strip()
    )


def _flatten_index(nodes: list[Any]) -> dict[int, dict[str, Any]]:
    entries: dict[int, dict[str, Any]] = {}

    def visit(node: Any) -> None:
        if not isinstance(node, dict):
            return
        node_id = node.get("id")
        if isinstance(node_id, int):
            entries[node_id] = {
                "id": node_id,
                "title": node.get("title"),
                "title_level": node.get("title_level"),
                "page_id": node.get("page_id"),
                "to_page_id": node.get("to_page_id"),
                "page": node.get("page"),
                "parent_id": node.get("parent"),
                "part_name": node.get("part_name"),
            }
        children = node.get("children")
        if isinstance(children, list):
            for child in children:
                visit(child)

    for item in nodes:
        visit(item)
    flattened: dict[int, dict[str, Any]] = {}
    for node_id, entry in entries.items():
        ancestors: list[dict[str, Any]] = []
        seen: set[int] = set()
        parent_id = entry.get("parent_id")
        while isinstance(parent_id, int) and parent_id in entries and parent_id not in seen:
            seen.add(parent_id)
            parent = entries[parent_id]
            ancestors.append(parent)
            parent_id = parent.get("parent_id")
        ancestors.reverse()
        flattened[node_id] = {"entry": entry, "parent_path": ancestors}
    return flattened


def parse_book(definition: BookDefinition, source_dir: Path = DEFAULT_SOURCE_DIR) -> ParsedBook:
    path = source_dir / definition.filename
    try:
        raw = path.read_bytes()
    except OSError as exc:
        raise AshqarSourceError(f"Cannot read {definition.filename} ({type(exc).__name__}).") from None
    if _sha256(raw) != definition.expected_sha256:
        raise AshqarSourceError(f"SHA-256 mismatch for {definition.filename}; source was not changed.")
    try:
        raw.decode("utf-8", errors="strict")
        document = json.loads(raw)
    except (UnicodeDecodeError, json.JSONDecodeError) as exc:
        raise AshqarSourceError(f"Invalid UTF-8/JSON in {definition.filename} ({type(exc).__name__}).") from None
    if not isinstance(document, dict) or not isinstance(document.get("pages"), list):
        raise AshqarSourceError(f"{definition.filename} has no pages array.")
    acquisition = document.get("_acquisition")
    if not isinstance(acquisition, dict) or acquisition.get("source_book_id") != definition.book_id:
        raise AshqarSourceError(f"External book ID differs in {definition.filename}.")
    if acquisition.get("listed_page_records") != definition.expected_records:
        raise AshqarSourceError(f"Listed record count differs in {definition.filename}.")
    if len(document["pages"]) != definition.expected_records:
        raise AshqarSourceError(f"Page count differs in {definition.filename}.")
    source_uri = acquisition.get("source_page")
    if not isinstance(source_uri, str) or not source_uri.startswith("https://"):
        raise AshqarSourceError(f"Source URI is missing or invalid in {definition.filename}.")
    page_uri_template = acquisition.get("api_page_template")
    if not isinstance(page_uri_template, str) or "{id}" not in page_uri_template or not page_uri_template.startswith("https://"):
        raise AshqarSourceError(f"Recorded API page URI template is missing or invalid in {definition.filename}.")
    retrieved_utc = acquisition.get("retrieved_utc")
    if not isinstance(retrieved_utc, str) or not retrieved_utc.strip():
        raise AshqarSourceError(f"Source retrieval timestamp is missing in {definition.filename}.")

    seen_ids: set[int] = set()
    pages: list[SourcePage] = []
    for ordinal, record in enumerate(document["pages"], start=1):
        if not isinstance(record, dict):
            raise AshqarSourceError(f"Non-object page record at ordinal {ordinal} in {definition.filename}.")
        external_id, source_page_number, content = record.get("id"), record.get("page"), record.get("content")
        if not isinstance(external_id, int) or external_id in seen_ids:
            raise AshqarSourceError(f"Missing or duplicate external page ID at ordinal {ordinal}.")
        seen_ids.add(external_id)
        if not isinstance(source_page_number, int) or not isinstance(content, str) or not content.strip():
            raise AshqarSourceError(f"Invalid printed page/content at ordinal {ordinal} in {definition.filename}.")
        part = record.get("part") if isinstance(record.get("part"), dict) else {}
        part_name = part.get("name") if isinstance(part.get("name"), str) else None
        part_id = part.get("id") if isinstance(part.get("id"), int) else None
        breadcrumbs = _title_path(record)
        # API page 0 is retained as-is; it is not asserted to be a printed page number.
        printed_page = source_page_number if source_page_number > 0 else None
        key = f"ketabonline-{definition.book_id}-page-id-{external_id}"
        content_hash = _sha256(content.encode("utf-8"))
        locator = {
            "source_system": "Ketabonline",
            "source_json_file": definition.filename,
            "source_json_sha256": definition.expected_sha256,
            "source_retrieved_utc": retrieved_utc,
            "source_page_uri": page_uri_template.replace("{id}", str(external_id)),
            "source_book_id": definition.book_id,
            "external_page_id": external_id,
            "source_api_page_number": source_page_number,
            "printed_page_number": printed_page,
            "printed_page_mapping": "source API label; not independently collated to print" if printed_page is not None else "not available from API page label 0",
            "record_ordinal": ordinal,
            "part_name": part_name,
            "part_external_id": part_id,
            "heading_breadcrumb": list(breadcrumbs),
            "source_content_format": "HTML retained verbatim",
        }
        pages.append(SourcePage(key, external_id, source_page_number, printed_page, part_name, part_id, ordinal,
                                content, content_hash, locator))
    index = document.get("book_index")
    index_data = index.get("data", []) if isinstance(index, dict) else []
    index_map = _flatten_index(index_data) if isinstance(index_data, list) else {}
    # Add the resolved original index node/path to each page locator where the API provides an index ID.
    for record, page in zip(document["pages"], pages, strict=True):
        index_id = record.get("index")
        resolved = index_map.get(index_id) if isinstance(index_id, int) else None
        page.locator["source_index_entry_id"] = index_id if isinstance(index_id, int) else None
        page.locator["source_index_entry"] = resolved["entry"] if resolved else None
        page.locator["source_index_parent_path"] = resolved["parent_path"] if resolved else []
    return ParsedBook(definition, path, source_uri, _sha256(raw), len(raw), retrieved_utc, tuple(pages),
                      len(index_data) if isinstance(index_data, list) else 0)


class _BlockHTMLParser(HTMLParser):
    """Extract reader-visible heading/paragraph blocks, leaving source HTML untouched."""

    def __init__(self) -> None:
        super().__init__(convert_charrefs=True)
        self.blocks: list[tuple[str, str]] = []
        self._active_kind: str | None = None
        self._active: list[str] = []
        self._skip_copy = 0
        self._fallback: list[str] = []

    def _finish(self) -> None:
        if self._active_kind is not None:
            text = "".join(self._active).strip()
            if text:
                self.blocks.append((self._active_kind, text))
        self._active_kind, self._active = None, []

    def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        attr = dict(attrs)
        classes = set((attr.get("class") or "").split())
        if "g-copy" in classes:
            self._skip_copy += 1
            return
        if self._skip_copy:
            return
        if tag in {"div", "p", "li", "blockquote"}:
            if self._active_kind is not None:
                self._finish()
            kind = "heading" if "g-title" in classes else "paragraph"
            self._active_kind, self._active = kind, []
        elif tag == "br" and self._active_kind is not None:
            self._active.append("\n")

    def handle_endtag(self, tag: str) -> None:
        if self._skip_copy:
            if tag == "a":
                self._skip_copy -= 1
            return
        if tag in {"div", "p", "li", "blockquote"}:
            self._finish()

    def handle_data(self, data: str) -> None:
        if self._skip_copy:
            return
        if self._active_kind is not None:
            self._active.append(data)
        elif data.strip():
            self._fallback.append(data)

    def finish(self) -> list[tuple[str, str]]:
        self._finish()
        if self._fallback:
            fallback = "".join(self._fallback).strip()
            if fallback:
                self.blocks.append(("paragraph", fallback))
        return self.blocks


def extract_blocks(page: SourcePage) -> tuple[TextBlock, ...]:
    parser = _BlockHTMLParser()
    parser.feed(page.original_html)
    parser.close()
    breadcrumb = tuple(page.locator["heading_breadcrumb"])
    headings = list(breadcrumb)
    output: list[TextBlock] = []
    for index, (kind, text) in enumerate(parser.finish(), start=1):
        if kind == "heading":
            headings = list(breadcrumb) + [text]
        output.append(TextBlock(kind, text, page, index, tuple(headings)))
    return tuple(output)


def normalize_arabic_for_search(text: str) -> str:
    """Versioned derived search form; never used for original_text or content hashes."""
    text = unicodedata.normalize("NFKC", text)
    text = re.sub(r"[\u064b-\u065f\u0670\u0640]", "", text)
    text = text.translate(str.maketrans({"أ": "ا", "إ": "ا", "آ": "ا", "ى": "ي"}))
    return re.sub(r"\s+", " ", text).strip()


def source_is_rag_eligible(
    *, rights_status: str, review_status: str, publication_status: str, rag_release_status: str
) -> bool:
    """Fail-closed gate for a future retrieval layer; ingestion alone never opens it."""
    return (
        rights_status == "approved"
        and review_status == "approved"
        and publication_status == "published"
        and rag_release_status == "approved"
    )


def build_rag_chunks(book: ParsedBook, target_words: int = TARGET_WORDS_PER_CHUNK) -> tuple[RagChunk, ...]:
    if target_words < 1:
        raise ValueError("target_words must be positive")
    blocks = [block for page in book.pages for block in extract_blocks(page)]
    chunks: list[RagChunk] = []
    group: list[TextBlock] = []
    words = 0
    active_heading: tuple[str, ...] | None = None

    def emit(oversize: bool = False) -> None:
        nonlocal group, words
        if not group:
            return
        rendered = "\n\n".join(block.text for block in group)
        refs = tuple(RagSourceRef(
            passage_key=b.page.passage_key,
            external_page_id=b.page.external_page_id,
            printed_page=b.page.printed_page,
            page_ordinal=b.page.ordinal,
            block_ordinal=b.block_ordinal,
            block_char_start=0,
            block_char_end=len(b.text),
        ) for b in group)
        ordinal = len(chunks) + 1
        chunks.append(RagChunk(
            chunk_key=f"chunk-{ordinal:06d}",
            source_work_key=book.definition.key,
            source_edition_key=book.definition.edition_key,
            ordinal=ordinal,
            heading_path=group[-1].heading_path,
            text=rendered,
            search_text=normalize_arabic_for_search(rendered),
            content_sha256=_sha256(rendered.encode("utf-8")),
            strategy_version=STRATEGY_VERSION,
            source_refs=refs,
            oversize_block=oversize,
        ))
        group, words = [], 0

    for block in blocks:
        block_words = len(block.text.split())
        if (active_heading is not None and block.heading_path != active_heading
                and group and group[-1].kind != "heading"):
            emit()
        if group and words + block_words > target_words:
            emit()
        group.append(block)
        words += block_words
        active_heading = block.heading_path
        if block_words > target_words:
            emit(oversize=True)
    emit()
    return tuple(chunks)


def summarize_book(book: ParsedBook, target_words: int = TARGET_WORDS_PER_CHUNK) -> dict[str, Any]:
    chunks = build_rag_chunks(book, target_words=target_words)
    return {
        "work_key": book.definition.key,
        "title": book.definition.title,
        "book_id": book.definition.book_id,
        "edition_key": book.definition.edition_key,
        "source_file": book.definition.filename,
        "source_sha256": book.source_sha256,
        "source_bytes": book.source_bytes,
        "source_retrieved_utc": book.retrieved_utc,
        "source_page_records": len(book.pages),
        "rag_chunks_preview": len(chunks),
        "index_records": book.index_record_count,
        "first_source_api_page_number": book.pages[0].source_page_number,
        "last_source_api_page_number": book.pages[-1].source_page_number,
        "first_printed_page": book.pages[0].printed_page,
        "last_printed_page": book.pages[-1].printed_page,
        "rights_status_for_scope": "approved_by_project_owner_reported_permission",
        "scientific_review_status": "pending",
        "publication_status": "draft",
        "rag_release_status": "pending",
    }


def summarize_source_book(book: ParsedBook) -> dict[str, Any]:
    """Source-only dry-run summary; intentionally does not build RAG chunks."""
    return {
        "work_key": book.definition.key,
        "title": book.definition.title,
        "author": SERIES_AUTHOR,
        "book_id": book.definition.book_id,
        "edition_key": book.definition.edition_key,
        "publisher": book.definition.publisher,
        "edition_label": book.definition.edition_label,
        "publication_year": book.definition.publication_year,
        "source_file": book.definition.filename,
        "source_uri": book.source_uri,
        "source_sha256": book.source_sha256,
        "source_bytes": book.source_bytes,
        "source_retrieved_utc": book.retrieved_utc,
        "source_page_records": len(book.pages),
        "unique_external_page_ids": len({page.external_page_id for page in book.pages}),
        "unique_passage_keys": len({page.passage_key for page in book.pages}),
        "index_records": book.index_record_count,
        "index_records_resolved": sum(page.locator["source_index_entry"] is not None for page in book.pages),
        "first_source_api_page_number": book.pages[0].source_page_number,
        "last_source_api_page_number": book.pages[-1].source_page_number,
        "first_printed_page": book.pages[0].printed_page,
        "last_printed_page": book.pages[-1].printed_page,
        "rights_status_for_scope": "approved_by_project_owner_reported_permission",
        "scientific_review_status": "pending",
        "publication_status": "draft",
        "rag_release_status": "pending",
    }


def parse_series(source_dir: Path = DEFAULT_SOURCE_DIR) -> tuple[ParsedBook, ...]:
    return tuple(parse_book(definition, source_dir) for definition in BOOKS)
