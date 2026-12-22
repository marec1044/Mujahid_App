from __future__ import annotations

import hashlib
import re
from dataclasses import dataclass
from pathlib import Path


@dataclass(frozen=True)
class HadithBook:
    key: str
    openiti_id: str
    title: str
    author: str
    repository: str
    commit: str
    relative_path: str
    edition: str
    expected_sha256: str
    hadith_heading_pattern: str | None = None
    section_heading_pattern: str | None = None

    @property
    def raw_url(self) -> str:
        return f"https://raw.githubusercontent.com/OpenITI/{self.repository}/{self.commit}/{self.relative_path}"


BOOKS = (
    HadithBook(
        "bulugh_al_maram", "0852IbnHajarCasqalani.BulughMaram.Shamela0009111-ara1",
        "Bulugh al-Maram", "Ahmad ibn Ali Ibn Hajar al-Asqalani", "0875AH",
        "84bcccb29e25e83b29d8a662c20a088d0d278a43",
        "data/0852IbnHajarCasqalani/0852IbnHajarCasqalani.BulughMaram/0852IbnHajarCasqalani.BulughMaram.Shamela0009111-ara1",
        "OpenITI metadata: Samir b. Amin al-Zuhairi; Dar al-Falaq, Riyadh; publication year not stated",
        "07ead668673e2e0d2d6a17afb01717e4805daf5beeb98cc53840b9f0cad8f45f",
        r"^###\s*\|\s*(\d+)\s+-"),
    HadithBook(
        "adab_al_mufrad", "0256Bukhari.AdabMufrad.JK000011-ara1",
        "al-Adab al-Mufrad", "Muhammad ibn Ismail al-Bukhari", "0275AH",
        "bcd338b0a4d98cfda90ff189320ddc4142e0f992",
        "data/0256Bukhari/0256Bukhari.AdabMufrad/0256Bukhari.AdabMufrad.JK000011-ara1",
        "OpenITI metadata: edited by Muhammad Fuad Abd al-Baqi; Dar al-Bashaer al-Islamiyya, Beirut; 1409/1989",
        "114f122aa941b307413036ea9e05387fc08fd658e6b7f2744715cd58443cbd83",
        r"^#\s+(\d+)\s", r"^#\s+(?:\||\d+\s)"),
    HadithBook(
        "riyad_al_salihin", "0676Nawawi.RiyadSalihin.Shamela0012014-ara1",
        "Riyad al-Salihin", "Yahya ibn Sharaf al-Nawawi", "0700AH",
        "392e5507e87835ec4ecde5bb7845010074dea245",
        "data/0676Nawawi/0676Nawawi.RiyadSalihin/0676Nawawi.RiyadSalihin.Shamela0012014-ara1.mARkdown",
        "OpenITI YAML: third edition, 1419/1998; Shuayb al-Arnaut; Muassasat al-Risala, Beirut",
        "568d7787f83eb14f9141d3b01a1e998ccf104857fef3b9b47c789a338ed51e81",
        r"^###\s*\|\|\|\s*\d+/(\d+)"),
)

_HEADER_END = re.compile(rb"(?m)^#META#Header#End#\r?\n")
_STRUCTURAL_HEADING = re.compile(rb"(?m)^###[^\r\n]*(?:\r?\n|$)")
_PAGE_MARKER = re.compile(r"(?:PageV\d+P\d+|\bms\d+\b)")
_NUMERIC_HADITH = re.compile(r"^###\s*\|\|\|\s*\d+/(\d+)")


class OpenITIHadithError(ValueError):
    pass


@dataclass(frozen=True)
class Passage:
    passage_key: str
    passage_type: str
    original_text: str
    content_sha256: str
    locator: dict[str, object]
    hadith_number: str | None


@dataclass(frozen=True)
class ParsedBook:
    book: HadithBook
    raw: bytes
    source_sha256: str
    metadata_bytes: bytes
    body_bytes: bytes
    passages: tuple[Passage, ...]


def parse_bytes(book: HadithBook, raw: bytes, *, enforce_pinned_hash: bool = True) -> ParsedBook:
    actual_sha = hashlib.sha256(raw).hexdigest()
    if enforce_pinned_hash and actual_sha != book.expected_sha256:
        raise OpenITIHadithError(f"SHA-256 mismatch for {book.openiti_id}; expected pinned source bytes.")
    try:
        raw.decode("utf-8", errors="strict")
    except UnicodeDecodeError:
        raise OpenITIHadithError(f"{book.openiti_id} is not valid UTF-8.") from None
    if b"\xef\xbf\xbd" in raw:
        raise OpenITIHadithError(f"{book.openiti_id} contains a replacement character.")
    header = _HEADER_END.search(raw)
    if not header:
        raise OpenITIHadithError(f"{book.openiti_id} has no OpenITI metadata terminator.")
    metadata_bytes = raw[:header.end()]
    body = raw[header.end():]
    heading_pattern = re.compile(book.section_heading_pattern.encode("ascii"), re.MULTILINE) \
        if book.section_heading_pattern else _STRUCTURAL_HEADING
    starts = list(heading_pattern.finditer(body))
    if not starts:
        raise OpenITIHadithError(f"{book.openiti_id} has no structural section headings.")
    # Retain the pre-heading preface and all intervening bytes as a standalone source passage.
    bounds = [0, *(match.start() for match in starts), len(body)]
    sections: list[tuple[int, bytes]] = []
    if starts[0].start() > 0:
        sections.append((0, body[:starts[1].start() if len(starts) > 1 else len(body)]))
    else:
        sections.append((0, body[0:starts[1].start() if len(starts) > 1 else len(body)]))
    sections.extend((starts[i].start(), body[starts[i].start():starts[i + 1].start() if i + 1 < len(starts) else len(body)])
                    for i in range(1, len(starts)))
    result: list[Passage] = []
    current_chapter: str | None = None
    for ordinal, (offset, section_bytes) in enumerate(sections, start=1):
        text = section_bytes.decode("utf-8", errors="strict")
        if not text.strip():
            raise OpenITIHadithError(f"Empty source section at ordinal {ordinal} in {book.openiti_id}.")
        heading = text.splitlines()[0] if text.splitlines() else ""
        number_pattern = re.compile(book.hadith_heading_pattern) if book.hadith_heading_pattern else _NUMERIC_HADITH
        number_match = number_pattern.match(heading)
        number = number_match.group(1) if number_match else None
        if number is None and heading.startswith(("# |", "### |")):
            current_chapter = heading
        passage_type = "hadith" if number is not None else ("preface" if ordinal == 1 and not heading.startswith("###") else "hadith_section")
        key = f"openiti:{book.openiti_id}:section:{ordinal:05d}"
        page_markers = _PAGE_MARKER.findall(text)
        digest = hashlib.sha256(section_bytes).hexdigest()
        result.append(Passage(
            passage_key=key,
            passage_type=passage_type,
            original_text=text,
            content_sha256=digest,
            locator={
                "source": {"project": "OpenITI", "openiti_id": book.openiti_id,
                           "repository": f"https://github.com/OpenITI/{book.repository}",
                           "commit": book.commit, "path": book.relative_path,
                           "sha256": actual_sha, "license": "CC BY-NC-SA 4.0"},
                "section_ordinal": ordinal,
                "source_byte_offset_after_metadata": offset,
                "source_heading": heading,
                "chapter_reference": current_chapter if number is not None else None,
                "source_hadith_number": number,
                "source_page_markers": page_markers,
                "source_bytes_sha256": digest,
            },
            hadith_number=number,
        ))
    reconstructed = b"".join(section.encode("utf-8") for section in (p.original_text for p in result))
    if reconstructed != body:
        raise OpenITIHadithError(f"Section boundaries do not reconstruct source body for {book.openiti_id}.")
    keys = [p.passage_key for p in result]
    if len(set(keys)) != len(keys):
        raise OpenITIHadithError(f"Duplicate stable section keys in {book.openiti_id}.")
    return ParsedBook(book, raw, actual_sha, metadata_bytes, body, tuple(result))


def load_local_book(book: HadithBook, source_dir: Path) -> ParsedBook:
    path = source_dir / f"{book.openiti_id}.mARkdown"
    if not path.is_file():
        raise OpenITIHadithError(f"Pinned source file is not present locally: {path}")
    return parse_bytes(book, path.read_bytes())


def summarize(parsed: ParsedBook) -> dict[str, object]:
    hadith_numbers = [p.hadith_number for p in parsed.passages if p.hadith_number is not None]
    return {
        "title": parsed.book.title,
        "openiti_id": parsed.book.openiti_id,
        "source_sha256": parsed.source_sha256,
        "source_bytes": len(parsed.raw),
        "passages": len(parsed.passages),
        "numbered_hadith_passages": len(hadith_numbers),
        "un-numbered_sections": len(parsed.passages) - len(hadith_numbers),
        "page_markers": sum(len(_PAGE_MARKER.findall(p.original_text)) for p in parsed.passages),
        "edition": parsed.book.edition,
    }
