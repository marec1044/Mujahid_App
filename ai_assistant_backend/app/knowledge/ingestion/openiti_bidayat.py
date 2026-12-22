from __future__ import annotations

import hashlib
import json
import re
from dataclasses import dataclass
from pathlib import Path
from typing import Any


OPENITI_ID = "0595IbnRushdHafid.BidayatMujtahid.JK000222-ara1"
COMMIT = "b9d1ba7f5ebe8250b4a3df6f4e54d51eb2806b1f"
REPOSITORY_URL = "https://github.com/OpenITI/0600AH"
RELATIVE_PATH = (
    "data/0595IbnRushdHafid/0595IbnRushdHafid.BidayatMujtahid/"
    "0595IbnRushdHafid.BidayatMujtahid.JK000222-ara1"
)
YAML_RELATIVE_PATH = RELATIVE_PATH + ".yml"
SOURCE_URL = f"https://raw.githubusercontent.com/OpenITI/0600AH/{COMMIT}/{RELATIVE_PATH}"
YAML_URL = f"https://raw.githubusercontent.com/OpenITI/0600AH/{COMMIT}/{YAML_RELATIVE_PATH}"
BLOB_URL = f"{REPOSITORY_URL}/blob/{COMMIT}/{RELATIVE_PATH}"
LICENSE_NAME = (
    "Creative Commons Attribution-NonCommercial-ShareAlike 4.0 International "
    "(CC BY-NC-SA 4.0)"
)
LICENSE_URL = "https://creativecommons.org/licenses/by-nc-sa/4.0/"
RIGHTS_STATUS = "pending"
EXPECTED_SOURCE_SHA256 = "7143190ae00ff814ea097ce0c032849c642deae8afc0bc046824dc318c1af1b2"
EXPECTED_SOURCE_BYTES = 2_899_321
EXPECTED_YAML_SHA256 = "2f2007bd7fec254e6d909818fd1bc348f54d440adb0229567fa464ef9b905e6b"
EXPECTED_YAML_BYTES = 833
EXPECTED_HEADING_COUNT = 432
EXPECTED_BOOK_COUNT = 72
EXPECTED_PAGE_MARKER_COUNT = 708
EXPECTED_AUTHOR = "محمد بن أحمد بن محمد بن رشد القرطبي أبو الوليد"
EXPECTED_TITLE = "بداية المجتهد ونهاية المقتصد"
EXPECTED_PUBLISHER = "دار الفكر"
EXPECTED_PLACE = "بيروت"

BACKEND_ROOT = Path(__file__).resolve().parents[4]
AUDIT_ROOT = BACKEND_ROOT / "reports" / "fiqh_source_audit" / "bidayat_al_mujtahid"
DEFAULT_SOURCE = BACKEND_ROOT / "reports" / "fiqh_source_audit" / "openiti_files" / "bidaya.txt"
DEFAULT_YAML = BACKEND_ROOT / "reports" / "fiqh_source_audit" / "openiti_files" / "bidaya.yml"
DEFAULT_AUDIT_MANIFEST = AUDIT_ROOT / "source_manifest.json"
DEFAULT_RIGHTS_DECISION = AUDIT_ROOT / "rights_decision.json"
MANIFEST_PATH = BACKEND_ROOT / "reports" / "fiqh_source_audit" / "manifest.json"

_HEADING_RE = re.compile(rb"^# \|.*$", re.M)
_BOOK_HEADING_RE = re.compile(r"^# \| كتاب\b")
_PAGE_RE = re.compile(rb"PageV[0-9]{2}P[0-9]{3}")
_MS_RE = re.compile(rb"\bms[0-9]+\b")
_ARABIC_RE = re.compile(r"[\u0600-\u06ff]")


class OpenITIBidayatValidationError(ValueError):
    """The pinned OpenITI Bidayat al-Mujtahid source is invalid or incomplete."""


class RightsDecisionError(ValueError):
    """A human rights decision is missing or does not match the pinned source."""


@dataclass(frozen=True)
class BidayatPassage:
    passage_key: str
    text: str
    raw_bytes: bytes
    content_sha256: str
    locator: dict[str, Any]
    ordinal: int
    heading_raw: str
    heading_path: tuple[str, ...]

    @property
    def passage_type(self) -> str:
        return "book"


@dataclass(frozen=True)
class ParsedBidayatSource:
    passages: tuple[BidayatPassage, ...]
    source_sha256: str
    source_bytes: int
    yaml_sha256: str
    yaml_bytes: int
    openiti_id: str
    commit: str
    source_uri: str
    yaml_uri: str
    author: str
    author_death_hijri: int
    title: str
    publisher: str
    place: str
    structural_heading_count: int
    book_heading_count: int
    page_marker_count: int
    manuscript_marker_count: int
    rights_status: str = RIGHTS_STATUS


def _sha256(raw: bytes) -> str:
    return hashlib.sha256(raw).hexdigest()


def _read_json(path: Path, label: str) -> dict[str, Any]:
    try:
        value = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, UnicodeDecodeError, json.JSONDecodeError) as exc:
        raise OpenITIBidayatValidationError(
            f"Could not read the {label} JSON ({type(exc).__name__})."
        ) from None
    if not isinstance(value, dict):
        raise OpenITIBidayatValidationError(f"The {label} JSON must contain an object.")
    return value


def _validate_version_yaml(raw: bytes) -> str:
    if len(raw) != EXPECTED_YAML_BYTES:
        raise OpenITIBidayatValidationError(
            f"Version YAML is {len(raw)} bytes; expected {EXPECTED_YAML_BYTES}."
        )
    try:
        text = raw.decode("utf-8", errors="strict")
    except UnicodeDecodeError:
        raise OpenITIBidayatValidationError("Version YAML is not valid UTF-8.") from None
    if _sha256(raw) != EXPECTED_YAML_SHA256:
        raise OpenITIBidayatValidationError("Version YAML SHA-256 differs from the pinned OpenITI file.")
    required = (
        f"00#VERS#URI######: {OPENITI_ID}",
        "PRIMARY_VERSION, CLEANED_VERSION",
        "OpenITI Clean operation, 2023",
    )
    if any(needle not in text for needle in required):
        raise OpenITIBidayatValidationError("Version YAML identity or Clean-version metadata differs.")
    return text


def _page_sequence_review(
    page_markers: list[dict[str, Any]],
) -> dict[str, Any]:
    reset_indexes = [
        index for index in range(1, len(page_markers))
        if page_markers[index]["marker"] <= page_markers[index - 1]["marker"]
    ]
    if len(reset_indexes) != 1:
        raise OpenITIBidayatValidationError(
            f"Expected one reviewed page-number reset; found {len(reset_indexes)}."
        )
    reset = reset_indexes[0]
    previous = page_markers[reset - 1]
    current = page_markers[reset]
    expected_run = ["PageV01P001", "PageV01P002", "PageV01P003", "PageV01P004"]
    reset_run = page_markers[reset:reset + len(expected_run)]
    resumed_index = reset + len(expected_run)
    resumed = page_markers[resumed_index] if resumed_index < len(page_markers) else None
    if (
        previous["marker"] != "PageV01P005"
        or [item["marker"] for item in reset_run] != expected_run
        or resumed is None
        or resumed["marker"] != "PageV01P005"
    ):
        raise OpenITIBidayatValidationError("The pinned source's reviewed page-marker sequence has changed.")
    return {
        "finding_id": "page-reset-preface-to-main-text",
        "interpretation": (
            "The sequence is most consistent with front matter numbered 1–5 followed by a main-text "
            "pagination reset to 1; it does not by itself indicate that prose was reordered. The P001–P004 "
            "markers are grouped on source lines 146–147, however, so their page-to-text alignment remains unverified."
        ),
        "previous_marker": previous,
        "reset_markers": reset_run,
        "resumption_marker": resumed,
        "source_order_changed": False,
        "proposed_treatment": (
            "Preserve the source bytes and marker order exactly. Record this review flag on the passages "
            "covering the reset; do not sort, delete, renumber, or normalize page markers. Verify alignment "
            "against a scan of the recorded Dar al-Fikr edition before treating page locators as authoritative."
        ),
        "review_status": "needs_page_image_confirmation",
    }


def parse_source_bytes(
    raw: bytes,
    yaml_raw: bytes,
    *,
    audit_manifest_path: Path = DEFAULT_AUDIT_MANIFEST,
    project_manifest_path: Path = MANIFEST_PATH,
) -> ParsedBidayatSource:
    if len(raw) != EXPECTED_SOURCE_BYTES:
        raise OpenITIBidayatValidationError(
            f"Source file is {len(raw)} bytes; expected {EXPECTED_SOURCE_BYTES}."
        )
    if _sha256(raw) != EXPECTED_SOURCE_SHA256:
        raise OpenITIBidayatValidationError("Source SHA-256 does not match the pinned OpenITI commit.")
    if raw.startswith(b"\xef\xbb\xbf") or b"\xef\xbf\xbd" in raw or b"\x00" in raw:
        raise OpenITIBidayatValidationError("Source contains a BOM, U+FFFD, or NUL byte.")
    try:
        text = raw.decode("utf-8", errors="strict")
    except UnicodeDecodeError:
        raise OpenITIBidayatValidationError("Source file is not valid UTF-8.") from None
    yaml_text = _validate_version_yaml(yaml_raw)

    project_manifest = _read_json(project_manifest_path, "project source manifest")
    records = [item for item in project_manifest.get("sources", []) if item.get("key") == "bidaya"]
    if len(records) != 1:
        raise OpenITIBidayatValidationError("Project manifest must contain exactly one bidaya record.")
    record = records[0]
    expected_project_record = {
        "repository": "OpenITI/0600AH",
        "repository_release_or_commit": COMMIT,
        "repository_path": RELATIVE_PATH,
        "openiti_id": OPENITI_ID,
        "file_url": SOURCE_URL,
        "saved_file": "openiti_files/bidaya.txt",
        "sha256": EXPECTED_SOURCE_SHA256,
        "bytes": EXPECTED_SOURCE_BYTES,
        "author": EXPECTED_AUTHOR,
        "author_death_hijri": 595,
        "title": EXPECTED_TITLE,
    }
    for key, expected in expected_project_record.items():
        if record.get(key) != expected:
            raise OpenITIBidayatValidationError(f"Project manifest field {key!r} differs from pinned source.")
    audit_manifest = _read_json(audit_manifest_path, "Bidayat audit")
    source_meta = audit_manifest.get("source", {})
    text_meta = audit_manifest.get("text", {})
    yaml_meta = audit_manifest.get("yaml", {})
    if (
        source_meta.get("commit") != COMMIT
        or source_meta.get("openiti_id") != OPENITI_ID
        or source_meta.get("text_url") != SOURCE_URL
        or source_meta.get("yaml_url") != YAML_URL
        or text_meta.get("sha256") != EXPECTED_SOURCE_SHA256
        or text_meta.get("bytes") != EXPECTED_SOURCE_BYTES
        or yaml_meta.get("sha256") != EXPECTED_YAML_SHA256
        or yaml_meta.get("bytes") != EXPECTED_YAML_BYTES
    ):
        raise OpenITIBidayatValidationError("Bidayat audit manifest differs from the pinned source files.")

    required_header = (
        "######OpenITI#",
        f"#META# 010.AuthorNAME\t:: {EXPECTED_AUTHOR}",
        "#META# 011.AuthorDIED\t:: 595",
        f"#META# 020.BookTITLE\t:: {EXPECTED_TITLE}",
        f"#META# 043.EdPUBLISHER\t:: {EXPECTED_PUBLISHER}",
        f"#META# 044.EdPLACE\t:: {EXPECTED_PLACE}",
        "#META#Header#End#",
    )
    if any(item not in text for item in required_header):
        raise OpenITIBidayatValidationError("OpenITI source header differs from audited identity metadata.")
    if "#META# 040.EdEDITOR\t:: NODATA" not in text or "#META# 045.EdYEAR\t:: NODATA" not in text:
        raise OpenITIBidayatValidationError("Unknown editor/year fields must remain explicitly unknown.")

    heading_matches: list[tuple[int, int, bytes]] = []
    line_records: list[tuple[int, int, bytes]] = []
    byte_offset = 0
    for line_number, line in enumerate(raw.splitlines(keepends=True), start=1):
        line_records.append((byte_offset, line_number, line))
        if line.startswith(b"# |"):
            heading_matches.append((byte_offset, line_number, line.rstrip(b"\r\n")))
        byte_offset += len(line)
    if len(heading_matches) != EXPECTED_HEADING_COUNT:
        raise OpenITIBidayatValidationError(
            f"Expected {EXPECTED_HEADING_COUNT} structural headings; found {len(heading_matches)}."
        )
    if heading_matches[0][0] == 0:
        raise OpenITIBidayatValidationError("First passage must preserve the OpenITI metadata header.")

    all_page_markers: list[dict[str, Any]] = []
    all_ms_markers: list[dict[str, Any]] = []
    for line_offset, line_number, line in line_records:
        for match in _PAGE_RE.finditer(line):
            all_page_markers.append({
                "marker": match.group().decode("ascii"),
                "source_byte_offset": line_offset + match.start(),
                "source_line": line_number,
            })
        for match in _MS_RE.finditer(line):
            all_ms_markers.append({
                "marker": match.group().decode("ascii"),
                "source_byte_offset": line_offset + match.start(),
                "source_line": line_number,
            })
    if len(all_page_markers) != EXPECTED_PAGE_MARKER_COUNT:
        raise OpenITIBidayatValidationError(
            f"Expected {EXPECTED_PAGE_MARKER_COUNT} page markers; found {len(all_page_markers)}."
        )
    page_review = _page_sequence_review(all_page_markers)
    ms_count = len(all_ms_markers)
    if ms_count != 1018:
        raise OpenITIBidayatValidationError(f"Expected 1018 manuscript markers; found {ms_count}.")

    headings = [
        {
            "source_byte_offset": offset,
            "source_line": line,
            "heading_raw": raw_heading.decode("utf-8", errors="strict"),
        }
        for offset, line, raw_heading in heading_matches
    ]
    book_count = sum(bool(_BOOK_HEADING_RE.match(item["heading_raw"])) for item in headings)
    if book_count != EXPECTED_BOOK_COUNT:
        raise OpenITIBidayatValidationError(
            f"Expected {EXPECTED_BOOK_COUNT} explicit كتاب headings; found {book_count}."
        )

    source_locator = {
        "project": "OpenITI",
        "repository": REPOSITORY_URL,
        "openiti_id": OPENITI_ID,
        "commit": COMMIT,
        "text_path": RELATIVE_PATH,
        "yaml_path": YAML_RELATIVE_PATH,
        "source_uri": SOURCE_URL,
        "yaml_uri": YAML_URL,
        "blob_uri": BLOB_URL,
        "source_sha256": _sha256(raw),
        "source_bytes": len(raw),
        "version_yaml_sha256": _sha256(yaml_raw),
        "license": LICENSE_NAME,
        "license_uri": LICENSE_URL,
        "attribution": f"OpenITI (Open Islamicate Texts Initiative), {OPENITI_ID}, commit {COMMIT}",
    }

    page_reset_offsets = {
        item["source_byte_offset"] for item in page_review["reset_markers"]
    } | {
        page_review["previous_marker"]["source_byte_offset"],
        page_review["resumption_marker"]["source_byte_offset"],
    }
    passages: list[BidayatPassage] = []
    heading_context: list[str] = []
    current_book: str | None = None
    for index, heading in enumerate(headings):
        raw_heading = heading["heading_raw"]
        if _BOOK_HEADING_RE.match(raw_heading):
            current_book = raw_heading[4:].strip()
            heading_context = [raw_heading]
        else:
            heading_context.append(raw_heading)
        start = 0 if index == 0 else heading["source_byte_offset"]
        end = headings[index + 1]["source_byte_offset"] if index + 1 < len(headings) else len(raw)
        section_raw = raw[start:end]
        if not section_raw.strip():
            raise OpenITIBidayatValidationError(f"Structural passage {index + 1} is empty.")
        section_text = section_raw.decode("utf-8", errors="strict")
        section_start_line = 1 + raw[:start].count(b"\n")
        section_end_line = section_start_line + section_raw.count(b"\n") - (
            1 if section_raw.endswith(b"\n") else 0
        )
        section_pages = [
            item for item in all_page_markers
            if start <= item["source_byte_offset"] < end
        ]
        section_ms = [
            item for item in all_ms_markers
            if start <= item["source_byte_offset"] < end
        ]
        locator: dict[str, Any] = {
            "source": source_locator,
            "unit_kind": "openiti_structural_section",
            "section_ordinal": index + 1,
            "section_count": EXPECTED_HEADING_COUNT,
            "heading_raw": raw_heading,
            "heading_source_byte_offset": heading["source_byte_offset"],
            "heading_source_line": heading["source_line"],
            "book_title_context": current_book,
            "heading_path": list(heading_context),
            "heading_path_semantics": (
                "Ordered source headings since the closest explicit كتاب heading; OpenITI supplies no numeric "
                "nesting levels here, so this breadcrumb does not assert a formally encoded parent-child hierarchy."
            ),
            "source_byte_start": start,
            "source_byte_end_exclusive": end,
            "source_line_start": section_start_line,
            "source_line_end": section_end_line,
            "source_page_markers": section_pages,
            "source_manuscript_markers": section_ms,
            "openiti_header_included": index == 0,
            "preserves_original_bytes": True,
        }
        if any(item["source_byte_offset"] in page_reset_offsets for item in section_pages):
            locator["review_flags"] = [page_review]
        passages.append(BidayatPassage(
            passage_key=f"openiti:{OPENITI_ID}:{COMMIT}:section:{index + 1:04d}",
            text=section_text,
            raw_bytes=section_raw,
            content_sha256=_sha256(section_raw),
            locator=locator,
            ordinal=index + 1,
            heading_raw=raw_heading,
            heading_path=tuple(heading_context),
        ))

    keys = [passage.passage_key for passage in passages]
    content_hashes = [passage.content_sha256 for passage in passages]
    if len(set(keys)) != EXPECTED_HEADING_COUNT:
        raise OpenITIBidayatValidationError("Structural passages contain duplicate stable keys.")
    if len(set(content_hashes)) != len(content_hashes):
        raise OpenITIBidayatValidationError("Structural passages contain duplicate full-content hashes.")
    if any(not passage.text.strip() for passage in passages):
        raise OpenITIBidayatValidationError("At least one structural passage is blank.")
    if not _ARABIC_RE.search(text) or any(not _ARABIC_RE.search(passage.text) for passage in passages):
        raise OpenITIBidayatValidationError("Arabic characters are missing from the source or a passage.")
    if b"".join(passage.raw_bytes for passage in passages) != raw:
        raise OpenITIBidayatValidationError("Structural passages do not reconstruct the original bytes exactly.")
    if "كمل كتاب الأقضية" not in text[-1200:] or "PageV02P356" not in text[-256:]:
        raise OpenITIBidayatValidationError("The source no longer ends at the audited closing marker.")

    return ParsedBidayatSource(
        passages=tuple(passages),
        source_sha256=_sha256(raw),
        source_bytes=len(raw),
        yaml_sha256=_sha256(yaml_raw),
        yaml_bytes=len(yaml_raw),
        openiti_id=OPENITI_ID,
        commit=COMMIT,
        source_uri=SOURCE_URL,
        yaml_uri=YAML_URL,
        author=EXPECTED_AUTHOR,
        author_death_hijri=595,
        title=EXPECTED_TITLE,
        publisher=EXPECTED_PUBLISHER,
        place=EXPECTED_PLACE,
        structural_heading_count=len(headings),
        book_heading_count=book_count,
        page_marker_count=len(all_page_markers),
        manuscript_marker_count=ms_count,
    )


def load_source_file(
    path: Path = DEFAULT_SOURCE,
    *,
    yaml_path: Path = DEFAULT_YAML,
    audit_manifest_path: Path = DEFAULT_AUDIT_MANIFEST,
    project_manifest_path: Path = MANIFEST_PATH,
) -> ParsedBidayatSource:
    try:
        raw = path.read_bytes()
        yaml_raw = yaml_path.read_bytes()
    except OSError as exc:
        raise OpenITIBidayatValidationError(
            f"Could not read pinned source input ({exc.filename or path})."
        ) from None
    return parse_source_bytes(
        raw,
        yaml_raw,
        audit_manifest_path=audit_manifest_path,
        project_manifest_path=project_manifest_path,
    )


def validate_rights_decision(
    path: Path,
    source: ParsedBidayatSource,
) -> dict[str, Any]:
    decision = _read_json(path, "rights decision")
    return validate_rights_decision_data(decision, source)


def validate_rights_decision_data(
    decision: dict[str, Any],
    source: ParsedBidayatSource,
) -> dict[str, Any]:
    required_fields = ("use_scope", "decision_basis")
    if decision.get("rights_status") != "approved":
        raise RightsDecisionError("The import is blocked: rights_status remains pending.")
    if decision.get("source_sha256") != source.source_sha256 or decision.get("commit") != source.commit:
        raise RightsDecisionError("Rights decision does not match this pinned source and commit.")
    if decision.get("license_name") != LICENSE_NAME:
        raise RightsDecisionError("Rights decision must name the actual CC BY-NC-SA 4.0 license.")
    if not all(decision.get(field) for field in required_fields):
        raise RightsDecisionError("Rights decision must record the use scope and decision basis.")
    for field in (
        "attribution_acknowledged", "noncommercial_acknowledged", "sharealike_acknowledged",
    ):
        if decision.get(field) is not True:
            raise RightsDecisionError(f"Rights decision must explicitly acknowledge {field}.")
    return decision


def summarize_source(source: ParsedBidayatSource) -> dict[str, Any]:
    manifest_hash = hashlib.sha256()
    for passage in source.passages:
        manifest_hash.update(passage.passage_key.encode("utf-8"))
        manifest_hash.update(b"\0")
        manifest_hash.update(passage.content_sha256.encode("ascii"))
        manifest_hash.update(b"\n")
    flagged = [
        passage.passage_key
        for passage in source.passages
        if passage.locator.get("review_flags")
    ]
    return {
        "openiti_id": source.openiti_id,
        "commit": source.commit,
        "source_uri": source.source_uri,
        "yaml_uri": source.yaml_uri,
        "source_sha256": source.source_sha256,
        "source_bytes": source.source_bytes,
        "yaml_sha256": source.yaml_sha256,
        "yaml_bytes": source.yaml_bytes,
        "title": source.title,
        "author": source.author,
        "author_death_hijri": source.author_death_hijri,
        "publisher": source.publisher,
        "place": source.place,
        "editor": None,
        "publication_year": None,
        "rights_status": source.rights_status,
        "passage_type": "book",
        "structural_heading_count": source.structural_heading_count,
        "book_heading_count": source.book_heading_count,
        "passages": len(source.passages),
        "empty_passages": 0,
        "duplicate_passage_keys": 0,
        "duplicate_content_hashes": 0,
        "arabic_integrity": "passed: strict UTF-8; every passage contains Arabic text",
        "page_marker_count": source.page_marker_count,
        "manuscript_marker_count": source.manuscript_marker_count,
        "page_reset_review_flags": flagged,
        "passage_manifest_sha256": manifest_hash.hexdigest(),
        "database_contacted": False,
    }
