from __future__ import annotations

import hashlib
import json
import re
from dataclasses import dataclass
from pathlib import Path
from typing import Any


OPENITI_ID = "0676Nawawi.MinhajTalibin.JK001168-ara1"
COMMIT = "392e5507e87835ec4ecde5bb7845010074dea245"
REPOSITORY_URL = "https://github.com/OpenITI/0700AH"
RELATIVE_PATH = (
    "data/0676Nawawi/0676Nawawi.MinhajTalibin/"
    "0676Nawawi.MinhajTalibin.JK001168-ara1"
)
SOURCE_URL = f"https://raw.githubusercontent.com/OpenITI/0700AH/{COMMIT}/{RELATIVE_PATH}"
BLOB_URL = f"{REPOSITORY_URL}/blob/{COMMIT}/{RELATIVE_PATH}"
LICENSE_NAME = "Creative Commons Attribution-NonCommercial-ShareAlike 4.0 International (CC BY-NC-SA 4.0)"
LICENSE_URL = "https://creativecommons.org/licenses/by-nc-sa/4.0/"
EXPECTED_SOURCE_SHA256 = "65857cbe558b71c69be01b55f5b0773c62f00013fda17e21f0d122574dfaf550"
EXPECTED_SOURCE_BYTES = 725546
EXPECTED_STRUCTURAL_HEADING_COUNT = 218
EXPECTED_PAGE_MARKER_COUNT = 164
EXPECTED_MANUSCRIPT_MARKER_COUNT = 257
EDITORIAL_START_BYTE = 720518
EDITORIAL_TEXT_END_BYTE = 725528
EDITORIAL_TEXT_START = "يقول الفقير إلى الله تعالى إبراهيم بن"
EDITORIAL_TEXT_END_MARKER = "PageV01P164"
EXPECTED_AUTHOR = "يحيى بن شرف النووي أبو زكريا"
EXPECTED_TITLE = "منهاج الطالبين وعمدة المفتين"
EXPECTED_PUBLISHER = "دار المعرفة"
EXPECTED_PLACE = "بيروت"
DEFAULT_SOURCE = (
    Path(__file__).resolve().parents[4]
    / "reports" / "fiqh_source_audit" / "openiti_files" / "minhaj.txt"
)
MANIFEST_PATH = Path(__file__).resolve().parents[4] / "reports" / "fiqh_source_audit" / "manifest.json"
RIGHTS_NOTE = (
    "The pinned OpenITI corpus release is identified as CC BY-NC-SA 4.0. This records the corpus "
    "license and does not independently establish rights in every third-party edition element. "
    "Keep the original file unchanged; preserve attribution and disclose any future adaptation."
)


class OpenITIMinhajValidationError(ValueError):
    """The pinned OpenITI Minhaj al-Talibin source is invalid or incomplete."""


@dataclass(frozen=True)
class MinhajPassage:
    passage_key: str
    text: str
    raw_bytes: bytes
    content_sha256: str
    locator: dict[str, Any]
    ordinal: int
    heading_raw: str | None

    @property
    def passage_type(self) -> str:
        return "book"


@dataclass(frozen=True)
class ParsedMinhajSource:
    passages: tuple[MinhajPassage, ...]
    source_sha256: str
    source_bytes: int
    openiti_id: str
    commit: str
    source_uri: str
    author: str
    title: str
    publisher: str
    place: str
    author_death_hijri: int
    madhhab: str
    structural_heading_count: int
    print_pages: int
    manuscript_markers: int
    suspected_editorial_preface: dict[str, Any]


def _sha256(raw: bytes) -> str:
    return hashlib.sha256(raw).hexdigest()


def _manifest_source(manifest_path: Path) -> dict[str, Any]:
    try:
        manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    except (OSError, UnicodeDecodeError, json.JSONDecodeError) as exc:
        raise OpenITIMinhajValidationError(
            f"Could not read the UTF-8 source manifest ({type(exc).__name__})."
        ) from None
    matches = [item for item in manifest.get("sources", []) if item.get("key") == "minhaj"]
    if len(matches) != 1:
        raise OpenITIMinhajValidationError("Manifest must contain exactly one minhaj source record.")
    return matches[0]


def parse_source_bytes(raw: bytes, *, manifest_path: Path = MANIFEST_PATH) -> ParsedMinhajSource:
    if len(raw) != EXPECTED_SOURCE_BYTES:
        raise OpenITIMinhajValidationError(
            f"Source file is {len(raw)} bytes; expected {EXPECTED_SOURCE_BYTES}."
        )
    try:
        text = raw.decode("utf-8", errors="strict")
    except UnicodeDecodeError:
        raise OpenITIMinhajValidationError("Source file is not valid UTF-8.") from None
    if b"\xef\xbf\xbd" in raw or b"\x00" in raw:
        raise OpenITIMinhajValidationError("Source contains a Unicode replacement character or NUL byte.")
    source_sha = _sha256(raw)
    if source_sha != EXPECTED_SOURCE_SHA256:
        raise OpenITIMinhajValidationError("Source SHA-256 does not match the pinned OpenITI commit.")

    record = _manifest_source(manifest_path)
    expected_manifest = {
        "openiti_id": OPENITI_ID,
        "repository": "OpenITI/0700AH",
        "repository_release_or_commit": COMMIT,
        "file_url": SOURCE_URL,
        "saved_file": "openiti_files/minhaj.txt",
        "sha256": EXPECTED_SOURCE_SHA256,
        "bytes": EXPECTED_SOURCE_BYTES,
        "author": EXPECTED_AUTHOR,
        "author_death_hijri": 676,
        "title": EXPECTED_TITLE,
        "madhhab": "شافعي",
    }
    for key, expected in expected_manifest.items():
        if record.get(key) != expected:
            raise OpenITIMinhajValidationError(f"Manifest field {key!r} differs from the pinned source.")
    edition = record.get("edition_as_recorded", {})
    if (edition.get("editor") is not None or edition.get("year") is not None
            or edition.get("edition_number") is not None
            or edition.get("publisher") != EXPECTED_PUBLISHER
            or edition.get("place") != EXPECTED_PLACE):
        raise OpenITIMinhajValidationError("Manifest edition metadata differs from the audited record.")
    if f"#META# 010.AuthorNAME\t:: {EXPECTED_AUTHOR}" not in text:
        raise OpenITIMinhajValidationError("OpenITI author metadata differs from the audited source header.")
    if f"#META# 020.BookTITLE\t:: {EXPECTED_TITLE}" not in text:
        raise OpenITIMinhajValidationError("OpenITI title metadata differs from the audited source header.")

    headings: list[tuple[int, int, bytes]] = []
    byte_offset = 0
    for line_number, line in enumerate(raw.splitlines(keepends=True), start=1):
        if line.startswith(b"# |"):
            headings.append((byte_offset, line_number, line.rstrip(b"\r\n")))
        byte_offset += len(line)
    if len(headings) != EXPECTED_STRUCTURAL_HEADING_COUNT:
        raise OpenITIMinhajValidationError(
            f"Expected {EXPECTED_STRUCTURAL_HEADING_COUNT} structural headings; found {len(headings)}."
        )
    if headings[0][0] == 0:
        raise OpenITIMinhajValidationError("The first section must retain the OpenITI metadata header.")

    start_marker = b"PageV01P162 "
    editorial_start_signature = EDITORIAL_TEXT_START.encode("utf-8")
    start_marker_pos = raw.rfind(start_marker, 0, EDITORIAL_START_BYTE)
    if (start_marker_pos < 0 or start_marker_pos + len(start_marker) != EDITORIAL_START_BYTE
            or raw[EDITORIAL_START_BYTE:EDITORIAL_START_BYTE + len(editorial_start_signature)]
            != editorial_start_signature):
        raise OpenITIMinhajValidationError("The audited editorial-preface start boundary has changed.")
    if not (headings[-1][0] < EDITORIAL_START_BYTE < len(raw)):
        raise OpenITIMinhajValidationError("The editorial-preface boundary is outside the final structural section.")
    p164 = raw.rfind(EDITORIAL_TEXT_END_MARKER.encode("ascii"))
    if p164 != EDITORIAL_TEXT_END_BYTE + 1 or raw[EDITORIAL_TEXT_END_BYTE:p164] != b" ":
        raise OpenITIMinhajValidationError("The audited editorial-preface end boundary has changed.")
    if not raw[p164:].startswith(b"PageV01P164 ms257"):
        raise OpenITIMinhajValidationError("The final page/manuscript markers differ from the audited source.")

    editorial_text = raw[EDITORIAL_START_BYTE:EDITORIAL_TEXT_END_BYTE]
    if EDITORIAL_TEXT_START.encode("utf-8") not in editorial_text:
        raise OpenITIMinhajValidationError("The suspected editorial text does not match its audited start.")
    editorial_span = {
        "classification": "suspected_editorial_preface",
        "attribution_status": "not_attributed_to_al_nawawi",
        "review_status": "needs_manual_review",
        "source_byte_start": EDITORIAL_START_BYTE,
        "source_byte_end_exclusive": EDITORIAL_TEXT_END_BYTE,
        "source_byte_length": EDITORIAL_TEXT_END_BYTE - EDITORIAL_START_BYTE,
        "source_line_start": 5888,
        "source_line_end": 5927,
        "source_start_signature": EDITORIAL_TEXT_START,
        "source_end_signature": "رحمه الله\n~~تعالى",
        "page_marker_inside_span": "PageV01P163",
        "preceding_page_marker_outside_span": "PageV01P162",
        "following_page_marker_outside_span": "PageV01P164",
        "following_manuscript_marker_outside_span": "ms257",
        "reason": (
            "The passage identifies Ibrahim ibn Hasan al-Anbani as a Cairo printing-press proofing-committee "
            "worker and discusses the later editorial margin. It is retained verbatim and not attributed to al-Nawawi."
        ),
    }

    source_locator = {
        "project": "OpenITI",
        "repository": REPOSITORY_URL,
        "openiti_id": OPENITI_ID,
        "commit": COMMIT,
        "source_uri": SOURCE_URL,
        "blob_uri": BLOB_URL,
        "source_sha256": source_sha,
        "source_bytes": len(raw),
        "license": LICENSE_NAME,
        "license_uri": LICENSE_URL,
        "attribution": f"OpenITI (Open Islamicate Texts Initiative), {OPENITI_ID}, commit {COMMIT}",
        "edition_metadata": {
            "publisher": EXPECTED_PUBLISHER,
            "place": EXPECTED_PLACE,
            "editor": None,
            "publication_year": None,
            "edition_number": None,
            "madhhab": "شافعي",
            "author_death_hijri": 676,
        },
    }

    passages: list[MinhajPassage] = []
    for index, (heading_start, heading_line, raw_heading) in enumerate(headings):
        section_start = 0 if index == 0 else heading_start
        section_end = headings[index + 1][0] if index + 1 < len(headings) else len(raw)
        if index == len(headings) - 1:
            section_end = EDITORIAL_START_BYTE
        section_raw = raw[section_start:section_end]
        if not section_raw:
            raise OpenITIMinhajValidationError(f"Structural section {index + 1} is empty.")
        heading_text = raw_heading.decode("utf-8", errors="strict")
        section_start_line = 1 + raw[:section_start].count(b"\n")
        section_end_line = section_start_line + section_raw.count(b"\n") - (
            1 if section_raw.endswith(b"\n") else 0
        )
        page_markers, manuscript_markers = _source_markers(section_raw, section_start, section_start_line)
        locator = _section_locator(
            source_locator, heading_text, heading_start, heading_line, section_start, section_end,
            section_start_line, section_end_line, index + 1, page_markers, manuscript_markers,
        )
        passages.append(MinhajPassage(
            passage_key=f"openiti:{OPENITI_ID}:{COMMIT}:section:{index + 1:03d}",
            text=section_raw.decode("utf-8", errors="strict"),
            raw_bytes=section_raw,
            content_sha256=_sha256(section_raw),
            locator=locator,
            ordinal=index + 1,
            heading_raw=heading_text,
        ))

    editorial_raw = raw[EDITORIAL_START_BYTE:]
    editorial_start_line = 1 + raw[:EDITORIAL_START_BYTE].count(b"\n")
    editorial_end_line = editorial_start_line + editorial_raw.count(b"\n") - (
        1 if editorial_raw.endswith(b"\n") else 0
    )
    page_markers, manuscript_markers = _source_markers(
        editorial_raw, EDITORIAL_START_BYTE, editorial_start_line
    )
    editorial_locator = {
        "source": source_locator,
        "unit_kind": "paratext",
        "paratext_kind": "suspected_editorial_preface",
        "section_ordinal": EXPECTED_STRUCTURAL_HEADING_COUNT + 1,
        "parent_structural_section_ordinal": EXPECTED_STRUCTURAL_HEADING_COUNT,
        "heading_raw": None,
        "source_byte_start": EDITORIAL_START_BYTE,
        "source_byte_end_exclusive": len(raw),
        "source_line_start": editorial_start_line,
        "source_line_end": editorial_end_line,
        "source_page_markers": page_markers,
        "source_manuscript_markers": manuscript_markers,
        "openiti_header_included": False,
        "preserves_original_bytes": True,
        "review_flags": [editorial_span],
        "review_notes": (
            "Kept as a separate verbatim source passage. The flagged editorial prose ends at byte 725528; "
            "the following space, PageV01P164, and ms257 remain in this passage as original source markup."
        ),
    }
    passages.append(MinhajPassage(
        passage_key=f"openiti:{OPENITI_ID}:{COMMIT}:paratext:suspected-editorial-preface:01",
        text=editorial_raw.decode("utf-8", errors="strict"),
        raw_bytes=editorial_raw,
        content_sha256=_sha256(editorial_raw),
        locator=editorial_locator,
        ordinal=EXPECTED_STRUCTURAL_HEADING_COUNT + 1,
        heading_raw=None,
    ))

    keys = [passage.passage_key for passage in passages]
    if len(set(keys)) != len(keys):
        raise OpenITIMinhajValidationError("Source produced duplicate passage keys.")
    if len(passages) != EXPECTED_STRUCTURAL_HEADING_COUNT + 1:
        raise OpenITIMinhajValidationError("Unexpected final passage count.")
    if b"".join(passage.raw_bytes for passage in passages) != raw:
        raise OpenITIMinhajValidationError("Passages do not reconstruct the original source bytes.")
    page_count = sum(len(passage.locator["source_page_markers"]) for passage in passages)
    manuscript_count = sum(len(passage.locator["source_manuscript_markers"]) for passage in passages)
    if page_count != EXPECTED_PAGE_MARKER_COUNT:
        raise OpenITIMinhajValidationError(f"Expected {EXPECTED_PAGE_MARKER_COUNT} page markers; found {page_count}.")
    if manuscript_count != EXPECTED_MANUSCRIPT_MARKER_COUNT:
        raise OpenITIMinhajValidationError(
            f"Expected {EXPECTED_MANUSCRIPT_MARKER_COUNT} manuscript markers; found {manuscript_count}."
        )

    return ParsedMinhajSource(
        passages=tuple(passages),
        source_sha256=source_sha,
        source_bytes=len(raw),
        openiti_id=OPENITI_ID,
        commit=COMMIT,
        source_uri=SOURCE_URL,
        author=EXPECTED_AUTHOR,
        title=EXPECTED_TITLE,
        publisher=EXPECTED_PUBLISHER,
        place=EXPECTED_PLACE,
        author_death_hijri=676,
        madhhab="شافعي",
        structural_heading_count=len(headings),
        print_pages=page_count,
        manuscript_markers=manuscript_count,
        suspected_editorial_preface=editorial_span,
    )


def _source_markers(raw: bytes, base_offset: int, start_line: int) -> tuple[list[dict], list[dict]]:
    pages = [{
        "marker": match.group().decode("ascii"),
        "source_byte_offset": base_offset + match.start(),
        "source_line": start_line + raw[:match.start()].count(b"\n"),
    } for match in re.finditer(rb"PageV[0-9]{2}P[0-9]{3}", raw)]
    manuscript = [{
        "marker": match.group().decode("ascii"),
        "source_byte_offset": base_offset + match.start(),
        "source_line": start_line + raw[:match.start()].count(b"\n"),
    } for match in re.finditer(rb"\bms[0-9]+\b", raw)]
    return pages, manuscript


def _section_locator(
    source: dict[str, Any], heading: str, heading_offset: int, heading_line: int,
    start: int, end: int, start_line: int, end_line: int, ordinal: int,
    pages: list[dict], manuscript: list[dict],
) -> dict[str, Any]:
    return {
        "source": source,
        "unit_kind": "structural_section",
        "section_ordinal": ordinal,
        "section_count": EXPECTED_STRUCTURAL_HEADING_COUNT,
        "heading_raw": heading,
        "heading_source_byte_offset": heading_offset,
        "heading_source_line": heading_line,
        "source_byte_start": start,
        "source_byte_end_exclusive": end,
        "source_line_start": start_line,
        "source_line_end": end_line,
        "source_page_markers": pages,
        "source_manuscript_markers": manuscript,
        "openiti_header_included": ordinal == 1,
        "preserves_original_bytes": True,
    }


def load_source_file(path: Path = DEFAULT_SOURCE, *, manifest_path: Path = MANIFEST_PATH) -> ParsedMinhajSource:
    try:
        raw = path.read_bytes()
    except OSError as exc:
        raise OpenITIMinhajValidationError(f"Could not read OpenITI source file: {exc.filename or path}") from None
    return parse_source_bytes(raw, manifest_path=manifest_path)


def summarize_source(source: ParsedMinhajSource) -> dict[str, Any]:
    reconstructed = b"".join(passage.raw_bytes for passage in source.passages)
    def locator_summary(passage: MinhajPassage) -> dict[str, Any]:
        pages = passage.locator["source_page_markers"]
        manuscript = passage.locator["source_manuscript_markers"]
        return {
            "passage_key": passage.passage_key,
            "section_ordinal": passage.ordinal,
            "unit_kind": passage.locator["unit_kind"],
            "heading_raw": passage.heading_raw,
            "source_byte_start": passage.locator["source_byte_start"],
            "source_byte_end_exclusive": passage.locator["source_byte_end_exclusive"],
            "source_line_start": passage.locator["source_line_start"],
            "source_line_end": passage.locator["source_line_end"],
            "page_marker_count": len(pages),
            "first_page_marker": pages[0] if pages else None,
            "last_page_marker": pages[-1] if pages else None,
            "manuscript_marker_count": len(manuscript),
            "first_manuscript_marker": manuscript[0] if manuscript else None,
            "last_manuscript_marker": manuscript[-1] if manuscript else None,
            "review_flags": passage.locator.get("review_flags", []),
        }
    return {
        "openiti_id": source.openiti_id,
        "commit": source.commit,
        "source_uri": source.source_uri,
        "title": source.title,
        "author": source.author,
        "author_death_hijri": source.author_death_hijri,
        "madhhab": source.madhhab,
        "publisher": source.publisher,
        "place": source.place,
        "editor": None,
        "publication_year": None,
        "edition_number": None,
        "source_bytes": source.source_bytes,
        "source_sha256": source.source_sha256,
        "structural_headings": source.structural_heading_count,
        "passages": len(source.passages),
        "editorial_passages": 1,
        "page_markers": source.print_pages,
        "manuscript_markers": source.manuscript_markers,
        "first_passage_locator": locator_summary(source.passages[0]),
        "last_structural_passage_locator": locator_summary(source.passages[-2]),
        "editorial_passage_locator": locator_summary(source.passages[-1]),
        "suspected_editorial_preface": source.suspected_editorial_preface,
        "text_preserved_verbatim": len(reconstructed) == source.source_bytes
        and _sha256(reconstructed) == source.source_sha256,
        "review_status": "pending",
        "publication_status": "draft",
    }
