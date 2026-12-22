from __future__ import annotations

import hashlib
import json
import re
from dataclasses import dataclass
from html.parser import HTMLParser
from pathlib import Path
from typing import Any


BOOK_ID = 22726
BOOK_URL = "https://qurangallery.com/maktabah/book/22726"
PDF_FIRST_EDITION_URL = "https://d1.islamhouse.com/data/ar/ih_books/single_01/ar_The_Facilitated_Fiqh.pdf"
PDF_SECOND_EDITION_URL = "https://d1.islamhouse.com/data/ar/ih_books/single_01/ar_The_Facilitated_Fiqh2.pdf"
LICENSE_STATUS = "pending"
EXPECTED_TOC_COUNT = 535
EXPECTED_PAGE_COUNT = 439
EXPECTED_PRINTED_LAST_PAGE = "1/ 426"
EXPECTED_EXTRACTED_TEXT_BYTES = 979077
EXPECTED_EXTRACTED_TEXT_SHA256 = "9887005d3ece7bfeed4bdcf02fab5759232bbde67f2dbca2e3ad7dedfc97859a"
PAGE_FILES = ("00.html", "100.html", "200.html", "300.html", "400.html")
EXPECTED_FILES = {
    "meta.json": (55662, "6eebe178864c8cc3dda058895104f7e214804bdc39f5f1d025cba3c950ada12f"),
}
ARABIC_RE = re.compile(r"[\u0600-\u06ff]")


class FiqhMuyassarValidationError(ValueError):
    """Pinned text bundle or its structure is invalid."""


class RightsDecisionError(ValueError):
    """No valid explicit rights approval exists for this exact source bundle."""


@dataclass(frozen=True)
class Passage:
    passage_key: str
    text: str
    content_sha256: str
    locator: dict[str, Any]
    ordinal: int
    heading: str | None

    @property
    def passage_type(self) -> str:
        return "book"


@dataclass(frozen=True)
class ParsedSource:
    passages: tuple[Passage, ...]
    source_sha256: str
    source_bytes: int
    extracted_text: str
    book_id: int
    page_count: int
    toc_count: int
    title: str
    author: str
    publisher: str
    publication_year_hijri: int
    edition_number: int
    source_uri: str


def _sha(raw: bytes) -> str:
    return hashlib.sha256(raw).hexdigest()


class _BookHTMLParser(HTMLParser):
    """Extract the visible Arabic text and heading anchors from article.pg nodes."""

    _BLOCKS = {"p", "h1", "h2", "h3", "h4", "h5", "h6", "br", "li"}

    def __init__(self) -> None:
        super().__init__(convert_charrefs=True)
        self.pages: list[dict[str, Any]] = []
        self._page: dict[str, Any] | None = None
        self._skip_pm = 0
        self._skip_other = 0
        self._in_footnotes = 0

    def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        attr = dict(attrs)
        classes = set((attr.get("class") or "").split())
        if tag == "article" and "pg" in classes:
            if self._page is not None:
                raise FiqhMuyassarValidationError("Nested page article in source HTML.")
            self._page = {
                "page_id": attr.get("id", ""),
                "printed_label": attr.get("data-printed", ""),
                "events": [],
            }
            self._skip_pm = 0
            self._skip_other = 0
            self._in_footnotes = 0
            return
        if self._page is None:
            return
        if tag == "div" and "pm" in classes:
            self._skip_pm += 1
            return
        if self._skip_pm:
            return
        if tag in {"script", "style", "noscript"}:
            self._skip_other += 1
            return
        if self._skip_other:
            return
        if tag == "section" and "fn" in classes:
            self._in_footnotes += 1
            self._page["events"].append(("footnotes_start", None))
        if tag == "p" and (attr.get("id") or "").startswith("fn-"):
            self._page["events"].append(("footnote_ref", None))
        if tag in self._BLOCKS:
            self._page["events"].append(("text", "\n"))
        if tag in {"h2", "h3"} and (anchor := attr.get("id", "")).startswith("t"):
            if not anchor[1:].isdigit():
                raise FiqhMuyassarValidationError(f"Invalid heading anchor {anchor!r}.")
            self._page["events"].append(("heading", int(anchor[1:])))

    def handle_endtag(self, tag: str) -> None:
        if self._page is None:
            return
        if tag == "div" and self._skip_pm:
            self._skip_pm -= 1
            return
        if tag in {"script", "style", "noscript"} and self._skip_other:
            self._skip_other -= 1
            return
        if tag == "section" and self._in_footnotes:
            self._in_footnotes -= 1
            self._page["events"].append(("footnotes_end", None))
            return
        if tag == "article":
            self.pages.append(self._page)
            self._page = None
            return
        if not self._skip_pm and not self._skip_other and tag in self._BLOCKS:
            self._page["events"].append(("text", "\n"))

    def handle_data(self, data: str) -> None:
        if self._page is not None and not self._skip_pm and not self._skip_other and data:
            self._page["events"].append(("text", data))


def _clean_piece(text: str) -> str:
    # Keep every visible character; normalize HTML block layout only.
    text = text.replace("\r\n", "\n").replace("\r", "\n")
    text = re.sub(r"[\t\f\v ]+", " ", text)
    text = re.sub(r" *\n *", "\n", text)
    text = re.sub(r"\n{3,}", "\n\n", text)
    return text.strip("\n")


def parse_source_dir(source_dir: Path, *, verify_pinned: bool = True) -> ParsedSource:
    files: dict[str, bytes] = {}
    for name in (*EXPECTED_FILES, *PAGE_FILES):
        try:
            data = (source_dir / name).read_bytes()
        except OSError as exc:
            raise FiqhMuyassarValidationError(f"Missing pinned source input {name!r}.") from exc
        if verify_pinned and name in EXPECTED_FILES:
            expected_bytes, expected_sha = EXPECTED_FILES[name]
            if len(data) != expected_bytes or _sha(data) != expected_sha:
                raise FiqhMuyassarValidationError(f"Source input {name!r} differs from the audited snapshot.")
        files[name] = data

    try:
        meta = json.loads(files["meta.json"].decode("utf-8", errors="strict"))
    except (UnicodeDecodeError, json.JSONDecodeError):
        raise FiqhMuyassarValidationError("Book metadata is not valid UTF-8 JSON.") from None
    if meta.get("id") != BOOK_ID:
        raise FiqhMuyassarValidationError("Source book ID differs from the pinned Shamela ID.")
    toc = meta.get("toc")
    page_labels = meta.get("pages")
    if not isinstance(toc, list) or len(toc) != EXPECTED_TOC_COUNT:
        raise FiqhMuyassarValidationError("Unexpected table-of-contents entry count.")
    if not isinstance(page_labels, list) or len(page_labels) != EXPECTED_PAGE_COUNT:
        raise FiqhMuyassarValidationError("Unexpected page-label count.")

    toc_by_id: dict[int, tuple[int, int, str]] = {}
    for item in toc:
        if not isinstance(item, list) or len(item) != 4:
            raise FiqhMuyassarValidationError("A table-of-contents record has an invalid shape.")
        ident, printed_page, parent_id, title = item
        if not isinstance(ident, int) or ident in toc_by_id or not isinstance(title, str) or not title.strip():
            raise FiqhMuyassarValidationError("Table of contents contains duplicate IDs or a blank title.")
        if not isinstance(printed_page, int) or not 1 <= printed_page <= EXPECTED_PAGE_COUNT:
            raise FiqhMuyassarValidationError("Invalid digital-page locator in table of contents.")
        if not isinstance(parent_id, int) or parent_id < 0 or parent_id >= ident:
            raise FiqhMuyassarValidationError("Table-of-contents parent must precede its child.")
        toc_by_id[ident] = (printed_page, parent_id, title)
    if set(toc_by_id) != set(range(1, EXPECTED_TOC_COUNT + 1)):
        raise FiqhMuyassarValidationError("Table-of-contents IDs are not contiguous.")

    pages: list[dict[str, Any]] = []
    for name in PAGE_FILES:
        parser = _BookHTMLParser()
        try:
            parser.feed(files[name].decode("utf-8", errors="strict"))
            parser.close()
        except UnicodeDecodeError:
            raise FiqhMuyassarValidationError(f"Source HTML {name!r} is not valid UTF-8.") from None
        pages.extend(parser.pages)
    if len(pages) != EXPECTED_PAGE_COUNT:
        raise FiqhMuyassarValidationError(f"Expected {EXPECTED_PAGE_COUNT} source pages; found {len(pages)}.")
    if [page["page_id"] for page in pages] != [f"p{i}" for i in range(1, EXPECTED_PAGE_COUNT + 1)]:
        raise FiqhMuyassarValidationError("Source page IDs are missing, repeated, or out of order.")
    if [row[0] for row in page_labels] != list(range(1, EXPECTED_PAGE_COUNT + 1)):
        raise FiqhMuyassarValidationError("Page-label index is not complete and sequential.")
    printed_labels_by_page = {row[0]: row[2] for row in page_labels}
    if pages[-1]["printed_label"] != EXPECTED_PRINTED_LAST_PAGE:
        raise FiqhMuyassarValidationError("Source does not end at the audited printed page 426.")

    heading_hits: list[tuple[int, int, str]] = []
    segments: list[dict[str, Any]] = []
    current: dict[str, Any] = {"heading_id": None, "pieces": [], "pages": [], "footnote_refs": 0}
    all_page_texts: list[str] = []
    source_stream_parts: list[str] = []
    for page in pages:
        page_stream: list[str] = []
        for kind, value in page["events"]:
            if kind == "heading":
                if current["pieces"] or current["heading_id"] is not None:
                    segments.append(current)
                current = {"heading_id": value, "pieces": [], "pages": [], "footnote_refs": 0}
                if value not in toc_by_id:
                    raise FiqhMuyassarValidationError(f"HTML heading t{value} is absent from the TOC.")
                heading_hits.append((value, len(segments), page["page_id"]))
            else:
                if kind == "text":
                    page_stream.append(value)
                    source_stream_parts.append(value)
                    current["pieces"].append(value)
                    if value.strip() and page["page_id"] not in current["pages"]:
                        current["pages"].append(page["page_id"])
                elif kind == "footnote_ref":
                    current["footnote_refs"] += 1
        page_text = _clean_piece("".join(page_stream))
        if not page_text.strip():
            raise FiqhMuyassarValidationError(f"Source page {page['page_id']} contains no visible text.")
        if not ARABIC_RE.search(page_text):
            raise FiqhMuyassarValidationError(f"Arabic text is absent from source page {page['page_id']}.")
        page_label = page["printed_label"]
        all_page_texts.append(page_text)
        if page["page_id"] not in current["pages"]:
            current["pages"].append(page["page_id"])
        # The synthetic page separator belongs to the stable extracted source representation.
        current["pieces"].append("\n")
        source_stream_parts.append("\n")
    if current["pieces"] or current["heading_id"] is not None:
        segments.append(current)
    found = [hit[0] for hit in heading_hits]
    if found != list(range(1, EXPECTED_TOC_COUNT + 1)):
        raise FiqhMuyassarValidationError("Heading anchors do not occur once each in TOC order.")

    passages: list[Passage] = []
    extracted: list[str] = []
    for ordinal, segment in enumerate(segments, start=1):
        text = "".join(segment["pieces"])
        if not text or not ARABIC_RE.search(text):
            raise FiqhMuyassarValidationError(f"Extracted passage {ordinal} is empty or lacks Arabic text.")
        heading_id = segment["heading_id"]
        heading = None
        path: list[str] = []
        if heading_id is not None:
            printed_page, parent_id, heading = toc_by_id[heading_id]
            chain = [heading_id]
            while parent_id:
                chain.append(parent_id)
                parent_id = toc_by_id[parent_id][1]
            path = [toc_by_id[ident][2] for ident in reversed(chain)]
        if heading_id is None:
            content_class = "bibliographic_front_matter"
        elif heading_id <= 5:
            content_class = "editorial_preface"
        elif heading_id == 6:
            content_class = "work_introduction"
        else:
            content_class = "main_text"
        passage_key = f"qg:{BOOK_ID}:section:{ordinal:04d}"
        raw = text.encode("utf-8")
        passages.append(Passage(
            passage_key=passage_key,
            text=text,
            content_sha256=_sha(raw),
            locator={
                "source": {"platform": "QuranGallery / al-Maktaba al-Shamela", "book_id": BOOK_ID,
                           "source_uri": BOOK_URL, "printed_edition": "King Fahd Complex, 1424 AH",
                           "rights_status": LICENSE_STATUS},
                "unit_kind": "source_heading_section" if heading_id is not None else "front_matter",
                "content_class": content_class,
                "content_roles": (["body", "footnotes"] if segment["footnote_refs"] else ["body"]),
                "footnote_reference_count": segment["footnote_refs"],
                "footnotes_preserved_in_context": True,
                "ordinal": ordinal,
                "heading_id": heading_id,
                "heading_original": heading,
                "heading_path": path,
                "digital_page_start": toc_by_id[heading_id][0] if heading_id is not None else None,
                "printed_page_start": printed_labels_by_page[toc_by_id[heading_id][0]] if heading_id is not None else None,
                "digital_pages": list(segment["pages"]),
                "preserves_extracted_source_text": True,
            },
            ordinal=ordinal,
            heading=heading,
        ))
        extracted.append(text)

    # This digest covers the exact UTF-8 extracted stream used by passages; no normalization after this point.
    full_text = "".join(extracted)
    full_bytes = full_text.encode("utf-8")
    if verify_pinned and (len(full_bytes) != EXPECTED_EXTRACTED_TEXT_BYTES
                          or _sha(full_bytes) != EXPECTED_EXTRACTED_TEXT_SHA256):
        raise FiqhMuyassarValidationError("Extracted text differs from the audited content fingerprint.")
    if len({p.passage_key for p in passages}) != len(passages):
        raise FiqhMuyassarValidationError("Passage keys are not unique.")
    if len({p.content_sha256 for p in passages}) != len(passages):
        raise FiqhMuyassarValidationError("Duplicate passage content hashes were found.")
    if "".join(p.text for p in passages) != full_text or full_text != "".join(source_stream_parts):
        raise FiqhMuyassarValidationError("Passages do not reconstruct the extracted source text.")
    if len(toc_by_id) != EXPECTED_TOC_COUNT or len(heading_hits) != EXPECTED_TOC_COUNT:
        raise FiqhMuyassarValidationError("Not every original heading was retained.")
    return ParsedSource(
        passages=tuple(passages), source_sha256=_sha(full_bytes), source_bytes=len(full_bytes),
        extracted_text=full_text, book_id=BOOK_ID, page_count=len(pages), toc_count=len(toc),
        title=meta["name"], author=meta["authors"][0]["name"], publisher="مجمع الملك فهد لطباعة المصحف الشريف",
        publication_year_hijri=1424, edition_number=1, source_uri=BOOK_URL,
    )


def rights_decision_error(path: Path, source: ParsedSource) -> None:
    try:
        decision = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, UnicodeDecodeError, json.JSONDecodeError):
        raise RightsDecisionError("No readable rights decision is present; rights remain pending.") from None
    validate_rights_decision_data(decision, source)


def validate_rights_decision_data(decision: dict[str, Any], source: ParsedSource) -> dict[str, Any]:
    if decision.get("rights_status") != "approved":
        raise RightsDecisionError("Rights remain pending; the source offers no explicit reuse license.")
    if decision.get("source_sha256") != source.source_sha256:
        raise RightsDecisionError("Rights decision source hash does not match this exact extracted text.")
    if decision.get("source_id") != BOOK_ID:
        raise RightsDecisionError("Rights decision must identify Shamela book 22726.")
    for field in ("decision_basis", "use_scope", "rights_holder", "permission_summary",
                  "license_obligations_summary"):
        if not isinstance(decision.get(field), str) or not decision[field].strip():
            raise RightsDecisionError(f"Rights decision must document {field}.")
    if decision.get("attribution_acknowledged") is not True:
        raise RightsDecisionError("Attribution must be explicitly acknowledged.")
    if decision.get("noncommercial_acknowledged") is not True:
        raise RightsDecisionError("Noncommercial restrictions must be explicitly acknowledged.")
    if decision.get("faithful_text_acknowledged") is not True:
        raise RightsDecisionError("The exact-text preservation condition must be explicitly acknowledged.")
    if decision.get("commercial_future_reapproval_required") is not True:
        raise RightsDecisionError("Future commercial use must require renewed owner contact.")
    return decision


def summarize(source: ParsedSource) -> dict[str, Any]:
    return {
        "title": source.title,
        "author": source.author,
        "publisher": source.publisher,
        "edition": source.edition_number,
        "publication_year_hijri": source.publication_year_hijri,
        "stable_source_id": source.book_id,
        "source_uri": source.source_uri,
        "source_sha256": source.source_sha256,
        "source_bytes": source.source_bytes,
        "pages": source.page_count,
        "toc_entries": source.toc_count,
        "passages": len(source.passages),
        "empty_passages": sum(not p.text.strip() for p in source.passages),
        "duplicate_keys": len(source.passages) - len({p.passage_key for p in source.passages}),
        "duplicate_content_hashes": len(source.passages) - len({p.content_sha256 for p in source.passages}),
        "arabic_text_integrity": "passed: strict UTF-8 and Arabic characters on all pages and passages",
        "reconstruction": "passed: exact extracted UTF-8 text reassembles from ordered passages",
        "rights_status": LICENSE_STATUS,
        "database_contacted": False,
    }
