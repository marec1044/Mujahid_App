from __future__ import annotations

import hashlib
import json
import re
from dataclasses import dataclass
from pathlib import Path
from typing import Any


OPENITI_ID = "0593BurhanDinFarghaniMarghinani.HidayaFiSharhBidaya.JK000242-ara1"
COMMIT = "b9d1ba7f5ebe8250b4a3df6f4e54d51eb2806b1f"
REPOSITORY_URL = "https://github.com/OpenITI/0600AH"
RELATIVE_PATH = (
    "data/0593BurhanDinFarghaniMarghinani/0593BurhanDinFarghaniMarghinani.HidayaFiSharhBidaya/"
    "0593BurhanDinFarghaniMarghinani.HidayaFiSharhBidaya.JK000242-ara1"
)
SOURCE_URL = f"https://raw.githubusercontent.com/OpenITI/0600AH/{COMMIT}/{RELATIVE_PATH}"
BLOB_URL = f"{REPOSITORY_URL}/blob/{COMMIT}/{RELATIVE_PATH}"
LICENSE_NAME = "Creative Commons Attribution-NonCommercial-ShareAlike 4.0 International (CC BY-NC-SA 4.0)"
LICENSE_URL = "https://creativecommons.org/licenses/by-nc-sa/4.0/"
EXPECTED_SOURCE_SHA256 = "936f594767a0a889227015c6a5f497560c89de91ace09d0f542bbf295c3b98b1"
EXPECTED_SOURCE_BYTES = 3326541
EXPECTED_HEADING_COUNT = 228
EXPECTED_PAGE_MARKER_COUNT = 978
EXPECTED_MANUSCRIPT_MARKER_COUNT = 1153
EXPECTED_AUTHOR = "أبو الحسن علي بن أبي بكر بن عبد الجليل الرشداني المرغيناني"
SOURCE_HEADER_AUTHOR = "أبي الحسن علي بن أبي بكر بن عبد الجليل الرشداني المرغياني"
EXPECTED_TITLE = "الهداية شرح بداية المبتدي"
EXPECTED_PUBLISHER = "المكتبة الإسلامية"
PRINT_COLOPHON_START = "بعون الله تعالى قد تم طبع كتاب الهداية شرح"
DEFAULT_SOURCE = (
    Path(__file__).resolve().parents[4]
    / "reports" / "fiqh_source_audit" / "openiti_files" / "hidaya.txt"
)
MANIFEST_PATH = Path(__file__).resolve().parents[4] / "reports" / "fiqh_source_audit" / "manifest.json"
RIGHTS_NOTE = (
    "The pinned OpenITI corpus release is identified as CC BY-NC-SA 4.0. This records the corpus "
    "license and does not independently establish rights in every third-party edition element. "
    "Keep the original file unchanged; preserve attribution and disclose any future adaptation."
)


class OpenITIHidayaValidationError(ValueError):
    """The pinned OpenITI al-Hidaya source is invalid or incomplete."""


@dataclass(frozen=True)
class HidayaPassage:
    passage_key: str
    text: str
    raw_bytes: bytes
    content_sha256: str
    locator: dict[str, Any]
    ordinal: int
    heading_raw: str

    @property
    def passage_type(self) -> str:
        return "book"


@dataclass(frozen=True)
class ParsedHidayaSource:
    passages: tuple[HidayaPassage, ...]
    source_sha256: str
    source_bytes: int
    openiti_id: str
    commit: str
    source_uri: str
    author: str
    title: str
    publisher: str
    author_death_hijri: int
    madhhab: str
    manuscript_marker_count: int
    print_colophon: dict[str, Any]


def _sha256(raw: bytes) -> str:
    return hashlib.sha256(raw).hexdigest()


def _manifest_source(manifest_path: Path) -> dict[str, Any]:
    try:
        manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    except (OSError, UnicodeDecodeError, json.JSONDecodeError) as exc:
        raise OpenITIHidayaValidationError(
            f"Could not read the UTF-8 source manifest ({type(exc).__name__})."
        ) from None
    matches = [item for item in manifest.get("sources", []) if item.get("key") == "hidaya"]
    if len(matches) != 1:
        raise OpenITIHidayaValidationError("Manifest must contain exactly one hidaya source record.")
    return matches[0]


def parse_source_bytes(raw: bytes, *, manifest_path: Path = MANIFEST_PATH) -> ParsedHidayaSource:
    if len(raw) != EXPECTED_SOURCE_BYTES:
        raise OpenITIHidayaValidationError(
            f"Source file is {len(raw)} bytes; expected {EXPECTED_SOURCE_BYTES}."
        )
    try:
        text = raw.decode("utf-8", errors="strict")
    except UnicodeDecodeError:
        raise OpenITIHidayaValidationError("Source file is not valid UTF-8.") from None
    if b"\xef\xbf\xbd" in raw or b"\x00" in raw:
        raise OpenITIHidayaValidationError("Source contains a Unicode replacement character or NUL byte.")
    source_sha = _sha256(raw)
    if source_sha != EXPECTED_SOURCE_SHA256:
        raise OpenITIHidayaValidationError("Source SHA-256 does not match the pinned OpenITI commit.")

    record = _manifest_source(manifest_path)
    expected_manifest = {
        "openiti_id": OPENITI_ID,
        "repository_release_or_commit": COMMIT,
        "file_url": SOURCE_URL,
        "saved_file": "openiti_files/hidaya.txt",
        "sha256": EXPECTED_SOURCE_SHA256,
        "bytes": EXPECTED_SOURCE_BYTES,
        "author": EXPECTED_AUTHOR,
        "author_death_hijri": 593,
        "title": EXPECTED_TITLE,
        "madhhab": "حنفي",
    }
    for key, expected in expected_manifest.items():
        if record.get(key) != expected:
            raise OpenITIHidayaValidationError(f"Manifest field {key!r} differs from the pinned source.")
    edition = record.get("edition_as_recorded", {})
    if (edition.get("editor") is not None or edition.get("place") is not None
            or edition.get("year") is not None or edition.get("edition_number") is not None
            or edition.get("publisher") != EXPECTED_PUBLISHER):
        raise OpenITIHidayaValidationError("Manifest edition metadata differs from the audited record.")

    if f"#META# 010.AuthorNAME\t:: {SOURCE_HEADER_AUTHOR}" not in text:
        raise OpenITIHidayaValidationError("OpenITI author metadata differs from the audited source header.")
    if f"#META# 020.BookTITLE\t:: {EXPECTED_TITLE}" not in text:
        raise OpenITIHidayaValidationError("OpenITI title metadata differs from the audited source header.")

    headings: list[tuple[int, int, bytes, int]] = []
    byte_offset = 0
    for line_number, line in enumerate(raw.splitlines(keepends=True), start=1):
        if line.startswith(b"# |"):
            raw_heading = line.rstrip(b"\r\n")
            headings.append((byte_offset, line_number, raw_heading, len(headings) + 1))
        byte_offset += len(line)
    if len(headings) != EXPECTED_HEADING_COUNT:
        raise OpenITIHidayaValidationError(
            f"Expected {EXPECTED_HEADING_COUNT} OpenITI '# |' headings; found {len(headings)}."
        )
    if headings[0][0] == 0:
        raise OpenITIHidayaValidationError("The first passage must include the OpenITI metadata header.")

    colophon_bytes = PRINT_COLOPHON_START.encode("utf-8")
    if raw.count(colophon_bytes) != 1:
        raise OpenITIHidayaValidationError("Expected exactly one audited print-colophon marker in the source.")
    colophon_start = raw.index(colophon_bytes)
    colophon = {
        "classification": "suspected_print_colophon",
        "review_status": "needs_manual_review",
        "source_byte_start": colophon_start,
        "source_byte_end_exclusive": len(raw),
        "source_line_start": 1 + raw[:colophon_start].count(b"\n"),
        "source_line_end": len(raw.splitlines()),
        "text_raw": raw[colophon_start:].decode("utf-8", errors="strict"),
        "reason": "Tail states that printing of al-Hidaya was completed; retained verbatim for review.",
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
        "author_name_as_recorded_in_openiti_header": SOURCE_HEADER_AUTHOR,
        "author_name_as_recorded_in_audit_manifest": EXPECTED_AUTHOR,
        "author_death_hijri": 593,
        "madhhab": "حنفي",
        "edition_metadata": {
            "publisher": EXPECTED_PUBLISHER,
            "editor": None,
            "place": None,
            "publication_year": None,
            "edition_number": None,
            "volumes_as_recorded": 4,
        },
    }

    passages: list[HidayaPassage] = []
    for index, (heading_start, heading_line, raw_heading, ordinal) in enumerate(headings):
        start = 0 if index == 0 else heading_start
        end = headings[index + 1][0] if index + 1 < len(headings) else len(raw)
        section_raw = raw[start:end]
        if not section_raw:
            raise OpenITIHidayaValidationError(f"OpenITI section {ordinal} is empty.")
        section_text = section_raw.decode("utf-8", errors="strict")
        heading_text = raw_heading.decode("utf-8", errors="strict")
        section_start_line = 1 + raw[:start].count(b"\n")
        section_end_line = section_start_line + section_raw.count(b"\n") - (
            1 if section_raw.endswith(b"\n") else 0
        )
        page_markers = []
        for marker in re.finditer(rb"PageV[0-9]{2}P[0-9]{3}", section_raw):
            page_markers.append({
                "marker": marker.group().decode("ascii"),
                "source_byte_offset": start + marker.start(),
                "source_line": section_start_line + section_raw[:marker.start()].count(b"\n"),
            })
        manuscript_markers = []
        for marker in re.finditer(rb"\bms[0-9]+\b", section_raw):
            manuscript_markers.append({
                "marker": marker.group().decode("ascii"),
                "source_byte_offset": start + marker.start(),
                "source_line": section_start_line + section_raw[:marker.start()].count(b"\n"),
            })
        level_match = re.match(rb"# \|(\d+)", raw_heading)
        locator = {
            "source": source_locator,
            "unit_kind": "structural_section",
            "section_ordinal": ordinal,
            "section_count": EXPECTED_HEADING_COUNT,
            "heading_level": int(level_match.group(1)) if level_match else None,
            "heading_raw": heading_text,
            "heading_source_byte_offset": heading_start,
            "heading_source_line": heading_line,
            "source_byte_start": start,
            "source_byte_end_exclusive": end,
            "source_line_start": section_start_line,
            "source_line_end": section_end_line,
            "source_page_markers": page_markers,
            "source_manuscript_markers": manuscript_markers,
            "openiti_header_included": index == 0,
            "preserves_original_bytes": True,
        }
        if index == len(headings) - 1:
            locator["review_flags"] = [colophon]
        passages.append(HidayaPassage(
            passage_key=f"openiti:{OPENITI_ID}:{COMMIT}:section:{ordinal:03d}",
            text=section_text,
            raw_bytes=section_raw,
            content_sha256=_sha256(section_raw),
            locator=locator,
            ordinal=ordinal,
            heading_raw=heading_text,
        ))

    keys = [passage.passage_key for passage in passages]
    if len(set(keys)) != len(keys):
        raise OpenITIHidayaValidationError("Source produced duplicate passage keys.")
    if len(passages) != EXPECTED_HEADING_COUNT:
        raise OpenITIHidayaValidationError("Unexpected structural passage count.")
    if b"".join(passage.raw_bytes for passage in passages) != raw:
        raise OpenITIHidayaValidationError("Structural passages do not reconstruct the original source bytes.")
    page_count = sum(len(passage.locator["source_page_markers"]) for passage in passages)
    ms_count = sum(len(passage.locator["source_manuscript_markers"]) for passage in passages)
    if page_count != EXPECTED_PAGE_MARKER_COUNT:
        raise OpenITIHidayaValidationError(f"Expected {EXPECTED_PAGE_MARKER_COUNT} page markers; found {page_count}.")
    if ms_count != EXPECTED_MANUSCRIPT_MARKER_COUNT:
        raise OpenITIHidayaValidationError(
            f"Expected {EXPECTED_MANUSCRIPT_MARKER_COUNT} manuscript markers; found {ms_count}."
        )

    return ParsedHidayaSource(
        passages=tuple(passages),
        source_sha256=source_sha,
        source_bytes=len(raw),
        openiti_id=OPENITI_ID,
        commit=COMMIT,
        source_uri=SOURCE_URL,
        author=EXPECTED_AUTHOR,
        title=EXPECTED_TITLE,
        publisher=EXPECTED_PUBLISHER,
        author_death_hijri=593,
        madhhab="حنفي",
        manuscript_marker_count=ms_count,
        print_colophon=colophon,
    )


def load_source_file(path: Path = DEFAULT_SOURCE, *, manifest_path: Path = MANIFEST_PATH) -> ParsedHidayaSource:
    try:
        raw = path.read_bytes()
    except OSError as exc:
        raise OpenITIHidayaValidationError(f"Could not read OpenITI source file: {exc.filename or path}") from None
    return parse_source_bytes(raw, manifest_path=manifest_path)


def summarize_source(source: ParsedHidayaSource) -> dict[str, Any]:
    reconstructed = b"".join(passage.raw_bytes for passage in source.passages)
    locator_summaries = []
    for passage in source.passages:
        page_markers = passage.locator["source_page_markers"]
        manuscript_markers = passage.locator["source_manuscript_markers"]
        locator_summaries.append({
            "passage_key": passage.passage_key,
            "section_ordinal": passage.ordinal,
            "heading_level": passage.locator["heading_level"],
            "heading_raw": passage.heading_raw,
            "heading_source_byte_offset": passage.locator["heading_source_byte_offset"],
            "heading_source_line": passage.locator["heading_source_line"],
            "source_byte_start": passage.locator["source_byte_start"],
            "source_byte_end_exclusive": passage.locator["source_byte_end_exclusive"],
            "source_line_start": passage.locator["source_line_start"],
            "source_line_end": passage.locator["source_line_end"],
            "page_marker_count": len(page_markers),
            "first_page_marker": page_markers[0] if page_markers else None,
            "last_page_marker": page_markers[-1] if page_markers else None,
            "manuscript_marker_count": len(manuscript_markers),
            "first_manuscript_marker": manuscript_markers[0] if manuscript_markers else None,
            "last_manuscript_marker": manuscript_markers[-1] if manuscript_markers else None,
            "print_colophon_flagged": bool(passage.locator.get("review_flags")),
        })
    return {
        "openiti_id": source.openiti_id,
        "commit": source.commit,
        "source_uri": source.source_uri,
        "title": source.title,
        "author": source.author,
        "author_name_as_recorded_in_source_header": SOURCE_HEADER_AUTHOR,
        "author_death_hijri": source.author_death_hijri,
        "madhhab": source.madhhab,
        "publisher": source.publisher,
        "editor": None,
        "place": None,
        "publication_year": None,
        "edition_number": None,
        "volumes_as_recorded": 4,
        "source_bytes": source.source_bytes,
        "source_sha256": source.source_sha256,
        "passages": len(source.passages),
        "heading_level_counts": {
            str(level): sum(passage.locator["heading_level"] == level for passage in source.passages)
            for level in (1, 2)
        },
        "headings_without_numeric_level": sum(p.locator["heading_level"] is None for p in source.passages),
        "page_marker_total": sum(len(p.locator["source_page_markers"]) for p in source.passages),
        "manuscript_marker_total": sum(len(p.locator["source_manuscript_markers"]) for p in source.passages),
        "passage_locators": locator_summaries,
        "print_colophon": source.print_colophon,
        "text_preserved_verbatim": (
            len(reconstructed) == source.source_bytes
            and _sha256(reconstructed) == source.source_sha256
        ),
        "review_status": "pending",
        "publication_status": "draft",
    }
