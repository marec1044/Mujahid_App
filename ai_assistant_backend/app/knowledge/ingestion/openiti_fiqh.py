from __future__ import annotations

import hashlib
import json
import re
from dataclasses import dataclass
from pathlib import Path
from typing import Any


OPENITI_ID = "0386IbnAbiZaydQayrawani.Risala.JK000171-ara1"
COMMIT = "dd614f4faa317f66cec1d29ccba85c3ba3024726"
REPOSITORY_URL = "https://github.com/OpenITI/0400AH"
RELATIVE_PATH = (
    "data/0386IbnAbiZaydQayrawani/0386IbnAbiZaydQayrawani.Risala/"
    "0386IbnAbiZaydQayrawani.Risala.JK000171-ara1"
)
SOURCE_URL = f"https://raw.githubusercontent.com/OpenITI/0400AH/{COMMIT}/{RELATIVE_PATH}"
BLOB_URL = f"{REPOSITORY_URL}/blob/{COMMIT}/{RELATIVE_PATH}"
LICENSE_NAME = "Creative Commons Attribution-NonCommercial-ShareAlike 4.0 International (CC BY-NC-SA 4.0)"
LICENSE_URL = "https://creativecommons.org/licenses/by-nc-sa/4.0/"
EXPECTED_SOURCE_SHA256 = "ad0697bbdb24f2a84891fc43a0bac56c785f5f6e2da8961038e11b511c9bf7ca"
EXPECTED_SOURCE_BYTES = 235076
EXPECTED_AUTHOR = "عبد الله بن أبي زيد القيرواني أبو محمد"
EXPECTED_TITLE = "رسالة ابن أبي زيد القيرواني (الرسالة)"
EXPECTED_PUBLISHER = "دار الفكر"
EXPECTED_PLACE = "بيروت"
EXPECTED_HEADING_COUNT = 46
DEFAULT_SOURCE = (
    Path(__file__).resolve().parents[4]
    / "reports" / "fiqh_source_audit" / "openiti_files" / "risala.txt"
)
MANIFEST_PATH = Path(__file__).resolve().parents[4] / "reports" / "fiqh_source_audit" / "manifest.json"
RIGHTS_NOTE = (
    "The pinned OpenITI corpus release is identified as CC BY-NC-SA 4.0. This records the corpus "
    "license and does not independently establish rights in every third-party edition element. "
    "Keep the original file unchanged; preserve attribution and disclose any future adaptation."
)


class OpenITIFiqhValidationError(ValueError):
    """The pinned OpenITI al-Risala source is invalid or incomplete."""


@dataclass(frozen=True)
class FiqhPassage:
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
class ParsedFiqhSource:
    passages: tuple[FiqhPassage, ...]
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


def _sha256(raw: bytes) -> str:
    return hashlib.sha256(raw).hexdigest()


def _manifest_source(manifest_path: Path) -> dict[str, Any]:
    try:
        manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    except (OSError, UnicodeDecodeError, json.JSONDecodeError) as exc:
        raise OpenITIFiqhValidationError(
            f"Could not read the UTF-8 source manifest ({type(exc).__name__})."
        ) from None
    matches = [item for item in manifest.get("sources", []) if item.get("key") == "risala"]
    if len(matches) != 1:
        raise OpenITIFiqhValidationError("Manifest must contain exactly one risala source record.")
    return matches[0]


def parse_source_bytes(raw: bytes, *, manifest_path: Path = MANIFEST_PATH) -> ParsedFiqhSource:
    if len(raw) != EXPECTED_SOURCE_BYTES:
        raise OpenITIFiqhValidationError(
            f"Source file is {len(raw)} bytes; expected {EXPECTED_SOURCE_BYTES}."
        )
    try:
        text = raw.decode("utf-8", errors="strict")
    except UnicodeDecodeError:
        raise OpenITIFiqhValidationError("Source file is not valid UTF-8.") from None

    source_sha = _sha256(raw)
    if source_sha != EXPECTED_SOURCE_SHA256:
        raise OpenITIFiqhValidationError("Source SHA-256 does not match the pinned OpenITI commit.")
    record = _manifest_source(manifest_path)
    expected_manifest = {
        "openiti_id": OPENITI_ID,
        "repository_release_or_commit": COMMIT,
        "file_url": SOURCE_URL,
        "saved_file": "openiti_files/risala.txt",
        "sha256": EXPECTED_SOURCE_SHA256,
        "bytes": EXPECTED_SOURCE_BYTES,
        "author": EXPECTED_AUTHOR,
        "author_death_hijri": 386,
        "title": EXPECTED_TITLE,
    }
    for key, expected in expected_manifest.items():
        if record.get(key) != expected:
            raise OpenITIFiqhValidationError(f"Manifest field {key!r} differs from the pinned source.")
    edition = record.get("edition_as_recorded", {})
    if (edition.get("editor") is not None or edition.get("year") is not None
            or edition.get("edition_number") is not None
            or edition.get("publisher") != EXPECTED_PUBLISHER
            or edition.get("place") != EXPECTED_PLACE):
        raise OpenITIFiqhValidationError("Manifest edition metadata differs from the audited record.")

    # Partition by byte offsets at top-level OpenITI headings. The first slice
    # starts at byte zero so the complete metadata header stays with section 1.
    heading_matches: list[tuple[int, int, bytes]] = []
    byte_offset = 0
    for line_number, line in enumerate(raw.splitlines(keepends=True), start=1):
        if line.startswith(b"# |"):
            heading = line.rstrip(b"\r\n")
            heading_matches.append((byte_offset, line_number, heading))
        byte_offset += len(line)
    if len(heading_matches) != EXPECTED_HEADING_COUNT:
        raise OpenITIFiqhValidationError(
            f"Expected {EXPECTED_HEADING_COUNT} OpenITI '# |' headings; found {len(heading_matches)}."
        )
    if heading_matches[0][0] == 0:
        raise OpenITIFiqhValidationError("The first source passage must retain the OpenITI metadata header.")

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
    }
    passages: list[FiqhPassage] = []
    for index, (heading_start, heading_line, raw_heading) in enumerate(heading_matches):
        start = 0 if index == 0 else heading_start
        end = heading_matches[index + 1][0] if index + 1 < len(heading_matches) else len(raw)
        section_raw = raw[start:end]
        if not section_raw:
            raise OpenITIFiqhValidationError(f"OpenITI section {index + 1} is empty.")
        section_text = section_raw.decode("utf-8", errors="strict")
        heading_text = raw_heading.decode("utf-8", errors="strict")
        section_start_line = 1 + raw[:start].count(b"\n")
        section_end_line = section_start_line + section_raw.count(b"\n") - (1 if section_raw.endswith(b"\n") else 0)
        page_markers = []
        for marker in re.finditer(rb"PageV[0-9]{2}P[0-9]{3}", section_raw):
            marker_line = section_start_line + section_raw[:marker.start()].count(b"\n")
            page_markers.append({
                "marker": marker.group().decode("ascii"),
                "source_byte_offset": start + marker.start(),
                "source_line": marker_line,
            })
        passages.append(FiqhPassage(
            passage_key=f"openiti:{OPENITI_ID}:{COMMIT}:section:{index + 1:03d}",
            text=section_text,
            raw_bytes=section_raw,
            content_sha256=_sha256(section_raw),
            locator={
                "source": source_locator,
                "unit_kind": "structural_section",
                "section_ordinal": index + 1,
                "section_count": EXPECTED_HEADING_COUNT,
                "heading_raw": heading_text,
                "heading_source_byte_offset": heading_start,
                "heading_source_line": heading_line,
                "source_byte_start": start,
                "source_byte_end_exclusive": end,
                "source_line_start": section_start_line,
                "source_line_end": section_end_line,
                "source_page_markers": page_markers,
                "openiti_header_included": index == 0,
                "preserves_original_bytes": True,
            },
            ordinal=index + 1,
            heading_raw=heading_text,
        ))
    passage_keys = [passage.passage_key for passage in passages]
    if len(set(passage_keys)) != len(passage_keys):
        raise OpenITIFiqhValidationError("Source produced duplicate passage keys.")
    if b"".join(passage.raw_bytes for passage in passages) != raw:
        raise OpenITIFiqhValidationError("Structural passages do not reconstruct the original source bytes.")
    return ParsedFiqhSource(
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
        author_death_hijri=386,
    )


def load_source_file(path: Path = DEFAULT_SOURCE, *, manifest_path: Path = MANIFEST_PATH) -> ParsedFiqhSource:
    try:
        raw = path.read_bytes()
    except OSError as exc:
        raise OpenITIFiqhValidationError(f"Could not read OpenITI source file: {exc.filename or path}") from None
    return parse_source_bytes(raw, manifest_path=manifest_path)


def summarize_source(source: ParsedFiqhSource) -> dict[str, Any]:
    return {
        "openiti_id": source.openiti_id,
        "commit": source.commit,
        "source_uri": source.source_uri,
        "title": source.title,
        "author": source.author,
        "author_death_hijri": source.author_death_hijri,
        "publisher": source.publisher,
        "place": source.place,
        "editor": None,
        "publication_year": None,
        "edition_number": None,
        "source_bytes": source.source_bytes,
        "source_sha256": source.source_sha256,
        "passages": len(source.passages),
        "passage_keys": [item.passage_key for item in source.passages],
        "passage_locators": [
            {
                "passage_key": item.passage_key,
                "section_ordinal": item.ordinal,
                "heading_raw": item.heading_raw,
                "heading_source_byte_offset": item.locator["heading_source_byte_offset"],
                "heading_source_line": item.locator["heading_source_line"],
                "source_byte_start": item.locator["source_byte_start"],
                "source_byte_end_exclusive": item.locator["source_byte_end_exclusive"],
                "source_line_start": item.locator["source_line_start"],
                "source_line_end": item.locator["source_line_end"],
                "source_page_markers": item.locator["source_page_markers"],
            }
            for item in source.passages
        ],
        "text_preserved_verbatim": all(item.raw_bytes.decode("utf-8") == item.text for item in source.passages),
        "review_status": "pending",
        "publication_status": "draft",
    }
