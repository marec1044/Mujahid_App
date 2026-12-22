from __future__ import annotations

import hashlib
import json
import re
from dataclasses import dataclass
from pathlib import Path
from typing import Any


OPENITI_ID = "0792SadrDinIbnAbiCizzAdhraci.SharhCaqidaTahawiyya.Shamela0008352-ara1"
COMMIT = "207f8a9b756bbfee4e94fd928686504b68b1a183"
REPOSITORY_URL = "https://github.com/OpenITI/0800AH"
RELATIVE_PATH = (
    "data/0792SadrDinIbnAbiCizzAdhraci/0792SadrDinIbnAbiCizzAdhraci.SharhCaqidaTahawiyya/"
    + OPENITI_ID
)
SOURCE_URL = f"https://raw.githubusercontent.com/OpenITI/0800AH/{COMMIT}/{RELATIVE_PATH}"
YAML_URL = SOURCE_URL + ".yml"
LICENSE_NAME = "CC BY-NC-SA 4.0"
LICENSE_URL = "https://creativecommons.org/licenses/by-nc-sa/4.0/"
EXPECTED_SOURCE_SHA256 = "c651e518ef2d8411a34e192e0e29797d79f1ea9d6dd46e052cd1097b95fd7d27"
EXPECTED_SOURCE_BYTES = 1_274_943
EXPECTED_YAML_SHA256 = "8fd20bf6fbb015157218724b641fc5d23d6ae6284dd565ec115558c41b75c2a0"
EXPECTED_YAML_BYTES = 743
EXPECTED_HEADING_COUNT = 395
DEFAULT_SOURCE = (
    Path(__file__).resolve().parents[4]
    / "reports" / "aqida_source_audit" / "sharh_al_aqida_al_tahawiyya"
    / "openiti_files" / OPENITI_ID
)
DEFAULT_YAML = Path(str(DEFAULT_SOURCE) + ".yml")
MANIFEST_PATH = DEFAULT_SOURCE.parents[1] / "source_manifest.json"


class OpenITITahawiyyaValidationError(ValueError):
    """The pinned OpenITI Tahawiyya source is invalid or incomplete."""


@dataclass(frozen=True)
class Passage:
    passage_key: str
    raw_bytes: bytes
    content_sha256: str
    locator: dict[str, Any]
    ordinal: int

    @property
    def text(self) -> str:
        return self.raw_bytes.decode("utf-8", errors="strict")


@dataclass(frozen=True)
class ParsedSource:
    passages: tuple[Passage, ...]
    source_sha256: str
    source_bytes: int
    yaml_sha256: str
    heading_count: int
    page_markers: int
    manuscript_markers: int


def _sha(raw: bytes) -> str:
    return hashlib.sha256(raw).hexdigest()


def parse_source_bytes(raw: bytes, *, yaml_raw: bytes, manifest_path: Path = MANIFEST_PATH) -> ParsedSource:
    if len(raw) != EXPECTED_SOURCE_BYTES:
        raise OpenITITahawiyyaValidationError("Text byte size differs from the pinned OpenITI file.")
    if len(yaml_raw) != EXPECTED_YAML_BYTES:
        raise OpenITITahawiyyaValidationError("YAML byte size differs from the pinned companion file.")
    try:
        text = raw.decode("utf-8", errors="strict")
        yaml_text = yaml_raw.decode("utf-8", errors="strict")
    except UnicodeDecodeError:
        raise OpenITITahawiyyaValidationError("Text or YAML is not valid UTF-8.") from None
    if _sha(raw) != EXPECTED_SOURCE_SHA256:
        raise OpenITITahawiyyaValidationError("Text SHA-256 differs from the pinned OpenITI file.")
    if _sha(yaml_raw) != EXPECTED_YAML_SHA256:
        raise OpenITITahawiyyaValidationError("YAML SHA-256 differs from the pinned companion file.")
    if "\ufffd" in text or b"\x00" in raw:
        raise OpenITITahawiyyaValidationError("Text contains a replacement character or NUL byte.")
    try:
        manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    except (OSError, UnicodeDecodeError, json.JSONDecodeError) as exc:
        raise OpenITITahawiyyaValidationError(f"Cannot read source manifest ({type(exc).__name__}).") from None
    source = manifest.get("source", {})
    for key, expected in {
        "openiti_id": OPENITI_ID, "commit": COMMIT,
        "source_sha256": EXPECTED_SOURCE_SHA256, "source_bytes": EXPECTED_SOURCE_BYTES,
        "yaml_sha256": EXPECTED_YAML_SHA256, "yaml_bytes": EXPECTED_YAML_BYTES,
    }.items():
        if source.get(key) != expected:
            raise OpenITITahawiyyaValidationError(f"Manifest field {key!r} differs from pinned source.")
    if "#META# 020.BookTITLE\t:: شرح العقيدة الطحاوية" not in text:
        raise OpenITITahawiyyaValidationError("Book title metadata differs from source header.")
    if "#META# 041.EdNUMBER\t:: العاشرة، 1417هـ - 1997م" not in text:
        raise OpenITITahawiyyaValidationError("Edition metadata differs from source header.")
    if f"00#VERS#URI######: {OPENITI_ID}" not in yaml_text:
        raise OpenITITahawiyyaValidationError("YAML companion URI does not match text ID.")

    headings = list(re.finditer(rb"(?m)^### \|[^\r\n]*(?:\r?\n|$)", raw))
    if len(headings) != EXPECTED_HEADING_COUNT:
        raise OpenITITahawiyyaValidationError(f"Expected {EXPECTED_HEADING_COUNT} headings; found {len(headings)}.")
    # The first heading begins the first passage, retaining the OpenITI header with it.
    starts = [0] + [m.start() for m in headings[1:]]
    ends = starts[1:] + [len(raw)]
    passages: list[Passage] = []
    for idx, (start, end) in enumerate(zip(starts, ends), 1):
        piece = raw[start:end]
        if not piece.strip():
            raise OpenITITahawiyyaValidationError(f"Passage {idx} is empty.")
        heading = headings[idx - 1]
        line = raw[:heading.start()].count(b"\n") + 1
        page = [{"marker": m.group().decode("ascii"), "source_byte_offset": start + m.start()}
                for m in re.finditer(rb"PageV\d{2}P\d{3}", piece)]
        manuscript = [{"marker": m.group().decode("ascii"), "source_byte_offset": start + m.start()}
                      for m in re.finditer(rb"\bms\d+\b", piece)]
        heading_text = heading.group().decode("utf-8").rstrip("\r\n")
        component = "commentary_preface" if "مقدمة الشارح" in heading_text else "commentary_text_with_embedded_matn_and_notes"
        locator = {
            "source_openiti_id": OPENITI_ID, "source_commit": COMMIT,
            "unit_kind": "openiti_heading_block", "component_classification": component,
            "classification_limit": "OpenITI has no explicit byte boundaries separating the creed matn, commentary, and inline notes; no semantic split is asserted.",
            "heading_raw": heading_text, "section_ordinal": idx, "section_count": len(headings),
            "source_byte_start": start, "source_byte_end_exclusive": end,
            "source_line_start": raw[:start].count(b"\n") + 1,
            "heading_source_line": line,
            "source_page_markers": page, "source_manuscript_markers": manuscript,
            "preserves_original_bytes": True,
        }
        passages.append(Passage(f"openiti:{OPENITI_ID}:{COMMIT}:heading:{idx:03d}", piece, _sha(piece), locator, idx))
    if len({p.passage_key for p in passages}) != len(passages):
        raise OpenITITahawiyyaValidationError("Duplicate passage keys.")
    if b"".join(p.raw_bytes for p in passages) != raw:
        raise OpenITITahawiyyaValidationError("Passages do not reconstruct original source bytes.")
    page_total = sum(len(p.locator["source_page_markers"]) for p in passages)
    ms_total = sum(len(p.locator["source_manuscript_markers"]) for p in passages)
    return ParsedSource(tuple(passages), _sha(raw), len(raw), _sha(yaml_raw), len(headings), page_total, ms_total)


def load_source(source_path: Path = DEFAULT_SOURCE, yaml_path: Path = DEFAULT_YAML,
                manifest_path: Path = MANIFEST_PATH) -> ParsedSource:
    try:
        return parse_source_bytes(source_path.read_bytes(), yaml_raw=yaml_path.read_bytes(), manifest_path=manifest_path)
    except OSError as exc:
        raise OpenITITahawiyyaValidationError(f"Cannot read pinned source file: {exc.filename or source_path}") from None


def summarize(source: ParsedSource) -> dict[str, Any]:
    labels = [m["marker"] for p in source.passages for m in p.locator["source_page_markers"]]
    page_numbers: dict[int, list[int]] = {}
    for label in labels:
        match = re.fullmatch(r"PageV(\d{2})P(\d{3})", label)
        assert match is not None
        page_numbers.setdefault(int(match.group(1)), []).append(int(match.group(2)))
    page_gaps = {
        f"V{volume:02d}": [f"PageV{volume:02d}P{n:03d}" for n in range(min(nums), max(nums) + 1)
                            if n not in set(nums)]
        for volume, nums in page_numbers.items()
    }
    return {
        "openiti_id": OPENITI_ID, "commit": COMMIT,
        "source_sha256": source.source_sha256, "source_bytes": source.source_bytes,
        "yaml_sha256": source.yaml_sha256, "heading_count": source.heading_count,
        "passages_expected": len(source.passages), "page_markers": source.page_markers,
        "page_marker_gaps": {volume: gaps for volume, gaps in page_gaps.items() if gaps},
        "manuscript_markers": source.manuscript_markers,
        "passages_empty": sum(not p.raw_bytes.strip() for p in source.passages),
        "duplicate_passage_keys": len(source.passages) - len({p.passage_key for p in source.passages}),
        "duplicate_passage_hashes": len(source.passages) - len({p.content_sha256 for p in source.passages}),
        "byte_exact_reassembly": b"".join(p.raw_bytes for p in source.passages).__len__() == source.source_bytes
            and _sha(b"".join(p.raw_bytes for p in source.passages)) == source.source_sha256,
        "database_contacted": False,
    }
