from __future__ import annotations

import gzip
import hashlib
import io
import json
import re
import zipfile
from collections import Counter
from dataclasses import dataclass
from pathlib import Path
from typing import Any


RELEASE_VERSION = "0.1.0"
COLLECTION = "muslim"
EXPECTED_RECORDS = 7733
REPOSITORY_URL = "https://github.com/samt-qa/open-hadith-data"
RELEASE_URL = f"{REPOSITORY_URL}/releases/tag/v{RELEASE_VERSION}"
DATA_PATH = "jsonl/muslim.jsonl.gz"
MANIFEST_PATH = "manifest.json"
EXPECTED_ARCHIVE_SHA256 = "7d3a5f32f9a509affbb6921b8bbeaf589261e844a1e9db2a2779ea7797f20d7d"
EXPECTED_DATA_SHA256 = "f269d8a88dbaf8139c45c51d82db4810085dd6ddd3ab9a25a4c6fcab698631b9"
EXPECTED_MANIFEST_SHA256 = "efa8d19ca1edbe362a2c9ba7d65ab89bc53f30c05c4febc5eed79cd6875f9a33"
BASE_SHAMELA_ID = 711
WITNESS_SHAMELA_ID = 1727

RIGHTS_NOTE = (
    "Reuse permission for the open-hadith-data repository, including its Muslim collection, was "
    "reported orally by the Mujahid project team lead as granted by the repository owners, "
    "conditional on attribution. Attribute samt-qa and open-hadith-data and cite release v0.1.0. "
    "No written license or permission document was supplied. The repository's CC BY 4.0 covers "
    "its project-produced documentation, record structure, collation results and corrections; it "
    "is not asserted as a license for the underlying digitized Shamela 711 text or edition work. "
    "The repository's v0.1.0 PROVENANCE.md records publication rights for that digitized source "
    "as unresolved."
)


class OpenHadithMuslimValidationError(ValueError):
    """The pinned Open Hadith Data Muslim release is incomplete or inconsistent."""


@dataclass(frozen=True)
class MuslimRecord:
    source_id: str
    number: int | None
    text: str
    text_plain: str
    source_record: dict[str, Any]
    raw_jsonl_line: str
    passage_key: str
    content_sha256: str

    @property
    def locator(self) -> dict[str, Any]:
        # Retain the entire decoded release record losslessly, including text and
        # text_plain. original_text separately holds the exact published `text`.
        return {
            "source": {
                "project": "open-hadith-data",
                "repository": REPOSITORY_URL,
                "release": f"v{RELEASE_VERSION}",
                "collection": COLLECTION,
                "record_id": self.source_id,
                "data_path": DATA_PATH,
                "archive_sha256": EXPECTED_ARCHIVE_SHA256,
                "data_sha256": EXPECTED_DATA_SHA256,
                "manifest_sha256": EXPECTED_MANIFEST_SHA256,
                "base_edition": {
                    "shamela_id": BASE_SHAMELA_ID,
                    "title": "صحيح مسلم - ط التركية",
                },
                "second_witness": {
                    "shamela_id": WITNESS_SHAMELA_ID,
                    "title": "صحيح مسلم - ت عبد الباقي",
                    "role": "collation witness; not the base text",
                },
                "attribution": "open-hadith-data by samt-qa — " + REPOSITORY_URL,
                "rights_note": RIGHTS_NOTE,
            },
            "text_plain": self.text_plain,
            "raw_jsonl_line": self.raw_jsonl_line,
            "record": self.source_record,
        }


@dataclass(frozen=True)
class ParsedMuslim:
    records: tuple[MuslimRecord, ...]
    data_sha256: str
    manifest_sha256: str
    archive_sha256: str
    release_version: str = RELEASE_VERSION


def _sha256(payload: bytes) -> str:
    return hashlib.sha256(payload).hexdigest()


def _entry_bytes(bundle: zipfile.ZipFile, relative_path: str) -> bytes:
    matches = [name for name in bundle.namelist()
               if name == relative_path or name.endswith("/" + relative_path)]
    if len(matches) != 1:
        raise KeyError(relative_path)
    return bundle.read(matches[0])


def _required_object(row: dict[str, Any], field: str, context: str) -> dict[str, Any]:
    value = row.get(field)
    if not isinstance(value, dict):
        raise OpenHadithMuslimValidationError(f"{context} has no object field {field}.")
    return value


def _validate_row(row: Any, raw_jsonl_line: str, line_number: int, seen_ids: set[str]) -> MuslimRecord:
    if not isinstance(row, dict):
        raise OpenHadithMuslimValidationError(f"JSONL line {line_number} is not an object.")
    source_id = row.get("id")
    if not isinstance(source_id, str) or not re.fullmatch(
        r"muslim:(?:[1-9][0-9]*(?:\.[1-9][0-9]*)?|u[1-9][0-9]*)", source_id
    ):
        raise OpenHadithMuslimValidationError(f"Invalid original Muslim id at line {line_number}.")
    if source_id in seen_ids:
        raise OpenHadithMuslimValidationError(f"Duplicate source id {source_id}.")
    seen_ids.add(source_id)
    if row.get("collection") != COLLECTION:
        raise OpenHadithMuslimValidationError(f"Unexpected collection at line {line_number}.")

    number = row.get("number")
    if number is not None and (isinstance(number, bool) or not isinstance(number, int) or number < 1):
        raise OpenHadithMuslimValidationError(f"Invalid nullable primary number at line {line_number}.")
    source_id_number = source_id.split(":", 1)[1].split(".", 1)[0]
    if "." in source_id and int(source_id.rsplit(".", 1)[1]) < 2:
        raise OpenHadithMuslimValidationError(f"Invalid repeated-number id suffix at line {line_number}.")
    if source_id_number.startswith("u"):
        if number is not None:
            raise OpenHadithMuslimValidationError(f"Unnumbered source id {source_id} has a primary number.")
    elif number is None or int(source_id_number) != number:
        raise OpenHadithMuslimValidationError(f"Original id and primary number differ at line {line_number}.")

    text = row.get("text")
    if not isinstance(text, str) or not text.strip():
        raise OpenHadithMuslimValidationError(f"Missing or empty full text at line {line_number}.")
    text_plain = row.get("text_plain")
    if not isinstance(text_plain, str) or not text_plain.strip():
        raise OpenHadithMuslimValidationError(f"Missing or empty text_plain at line {line_number}.")

    numbers = _required_object(row, "numbers", source_id)
    printed = numbers.get("printed")
    if not isinstance(printed, list) or any(
        isinstance(value, bool) or not isinstance(value, int) or value < 1 for value in printed
    ):
        raise OpenHadithMuslimValidationError(f"{source_id} has invalid numbers.printed.")
    if number is None and printed:
        raise OpenHadithMuslimValidationError(f"Unnumbered source id {source_id} has printed numbers.")
    if number is not None and number not in printed:
        raise OpenHadithMuslimValidationError(f"{source_id} primary number is absent from numbers.printed.")

    kitab = _required_object(row, "kitab", source_id)
    if (isinstance(kitab.get("n"), bool) or not isinstance(kitab.get("n"), int)
            or kitab["n"] < 1 or not isinstance(kitab.get("title"), str) or not kitab["title"].strip()):
        raise OpenHadithMuslimValidationError(f"{source_id} has invalid kitab metadata.")
    bab = _required_object(row, "bab", source_id)
    bab_number = bab.get("n")
    if isinstance(bab_number, bool) or not isinstance(bab_number, int) or bab_number < 0:
        raise OpenHadithMuslimValidationError(f"{source_id} has invalid bab number.")
    if bab_number == 0:
        if bab.get("title") is not None:
            raise OpenHadithMuslimValidationError(f"{source_id} has inconsistent unassigned bab data.")
    elif not isinstance(bab.get("title"), str) or not bab["title"].strip():
        raise OpenHadithMuslimValidationError(f"{source_id} has incomplete assigned bab data.")

    edition = _required_object(row, "edition", source_id)
    if edition.get("shamela_id") != BASE_SHAMELA_ID:
        raise OpenHadithMuslimValidationError(f"{source_id} does not identify base Shamela 711.")
    _required_object(row, "refs", source_id)
    loc = row.get("loc")
    if not isinstance(loc, list) or any(
        not isinstance(item, dict)
        or any(isinstance(item.get(field), bool) or not isinstance(item.get(field), int)
               or item[field] < 1 for field in ("juz", "page"))
        for item in loc
    ):
        raise OpenHadithMuslimValidationError(f"{source_id} has invalid loc metadata.")

    return MuslimRecord(
        source_id=source_id,
        number=number,
        text=text,
        text_plain=text_plain,
        source_record=row,
        raw_jsonl_line=raw_jsonl_line,
        passage_key=f"open-hadith-data:v{RELEASE_VERSION}:{source_id}",
        content_sha256=_sha256(text.encode("utf-8")),
    )


def _parse_jsonl(raw_jsonl: bytes) -> tuple[MuslimRecord, ...]:
    records: list[MuslimRecord] = []
    seen_ids: set[str] = set()
    for line_number, raw_line in enumerate(raw_jsonl.splitlines(), start=1):
        if not raw_line:
            raise OpenHadithMuslimValidationError(f"Blank JSONL line at {line_number}.")
        try:
            raw_jsonl_line = raw_line.decode("utf-8", errors="strict")
            row = json.loads(raw_jsonl_line)
        except (UnicodeDecodeError, json.JSONDecodeError):
            raise OpenHadithMuslimValidationError(f"Invalid UTF-8 JSON at line {line_number}.") from None
        records.append(_validate_row(row, raw_jsonl_line, line_number, seen_ids))
    if len(records) != EXPECTED_RECORDS:
        raise OpenHadithMuslimValidationError(f"Found {len(records)} records; expected {EXPECTED_RECORDS}.")
    if len({record.passage_key for record in records}) != len(records):
        raise OpenHadithMuslimValidationError("Parsed source contains duplicate stable passage keys.")
    return tuple(records)


def parse_release_bytes(archive: bytes) -> ParsedMuslim:
    archive_sha = _sha256(archive)
    if archive_sha != EXPECTED_ARCHIVE_SHA256:
        raise OpenHadithMuslimValidationError("Release archive SHA-256 does not match pinned v0.1.0.")
    try:
        with zipfile.ZipFile(io.BytesIO(archive)) as bundle:
            manifest_raw = _entry_bytes(bundle, MANIFEST_PATH)
            compressed_data = _entry_bytes(bundle, DATA_PATH)
    except (KeyError, zipfile.BadZipFile, OSError):
        raise OpenHadithMuslimValidationError(
            "Release archive is missing manifest.json or the Muslim JSONL file."
        ) from None
    manifest_sha = _sha256(manifest_raw)
    if manifest_sha != EXPECTED_MANIFEST_SHA256:
        raise OpenHadithMuslimValidationError("Manifest SHA-256 differs from pinned v0.1.0.")
    try:
        manifest = json.loads(manifest_raw.decode("utf-8", errors="strict"))
    except (UnicodeDecodeError, json.JSONDecodeError):
        raise OpenHadithMuslimValidationError("Release manifest is not valid UTF-8 JSON.") from None
    if not isinstance(manifest, dict):
        raise OpenHadithMuslimValidationError("Release manifest root must be an object.")
    if manifest.get("version") != RELEASE_VERSION or manifest.get("counts", {}).get(COLLECTION) != EXPECTED_RECORDS:
        raise OpenHadithMuslimValidationError("Manifest version or Muslim count differs from pinned release.")
    base_edition = manifest.get("editions", {}).get(COLLECTION, {})
    if base_edition.get("shamela_id") != BASE_SHAMELA_ID:
        raise OpenHadithMuslimValidationError("Manifest does not identify base Shamela 711.")
    manifest_file = manifest.get("files", {}).get(DATA_PATH, {})
    data_sha = _sha256(compressed_data)
    if (not isinstance(manifest_file, dict) or data_sha != EXPECTED_DATA_SHA256
            or manifest_file.get("sha256") != data_sha):
        raise OpenHadithMuslimValidationError("Compressed Muslim JSONL hash differs from pinned manifest.")
    if manifest_file.get("bytes") != len(compressed_data):
        raise OpenHadithMuslimValidationError("Compressed Muslim JSONL byte length differs from manifest.")
    try:
        raw_jsonl = gzip.decompress(compressed_data)
    except (OSError, EOFError):
        raise OpenHadithMuslimValidationError("Muslim JSONL gzip data is corrupt.") from None
    records = _parse_jsonl(raw_jsonl)
    return ParsedMuslim(records, data_sha, manifest_sha, archive_sha)


def load_release_archive(path: Path) -> ParsedMuslim:
    try:
        archive = path.read_bytes()
    except OSError as exc:
        raise FileNotFoundError(f"Could not read release archive: {exc.filename or path}") from None
    return parse_release_bytes(archive)


def summarize_source(source: ParsedMuslim) -> dict[str, Any]:
    records = source.records
    number_counts = Counter(record.number for record in records if record.number is not None)
    text_counts = Counter(record.text for record in records)
    split_methods = Counter(record.source_record.get("matn_method") for record in records)
    confidences = Counter(record.source_record.get("matn_confidence") for record in records)
    isnad_matn = Counter((bool(record.source_record.get("isnad")),
                          bool(record.source_record.get("matn"))) for record in records)
    books = {record.source_record["kitab"]["n"] for record in records}
    book_bab = {(record.source_record["kitab"]["n"], record.source_record["bab"]["n"])
                for record in records}
    printed_number_groups = Counter(
        (record.source_record["kitab"]["n"], number)
        for record in records for number in record.source_record["numbers"].get("printed", [])
    )
    reference_counts = Counter(key for record in records for key in record.source_record.get("refs", {}))
    abd_al_baqi_values: set[int] = set()
    abd_al_baqi_records = 0
    for record in records:
        value = (record.source_record.get("numbers") or {}).get("abd_al_baqi")
        if value is None:
            continue
        abd_al_baqi_records += 1
        try:
            abd_al_baqi_values.add(int(value))
        except (TypeError, ValueError):
            continue
    abd_range = (range(min(abd_al_baqi_values), max(abd_al_baqi_values) + 1)
                 if abd_al_baqi_values else ())
    return {
        "records": len(records),
        "unique_ids": len({record.source_id for record in records}),
        "duplicate_passage_keys": len(records) - len({record.passage_key for record in records}),
        "unnumbered": sum(record.number is None for record in records),
        "explicitly_unnumbered": sum(
            bool((record.source_record.get("numbers") or {}).get("unnumbered")) for record in records
        ),
        "duplicate_number_groups_within_book": sum(count > 1 for count in printed_number_groups.values()),
        "records_in_repeated_printed_number_groups": sum(
            count for count in printed_number_groups.values() if count > 1
        ),
        "number_sub_field_records": sum(
            (record.source_record.get("numbers") or {}).get("sub") is not None for record in records
        ),
        "abd_al_baqi_records": abd_al_baqi_records,
        "abd_al_baqi_unique_numbers": len(abd_al_baqi_values),
        "abd_al_baqi_gaps_in_observed_range": [
            number for number in abd_range if number not in abd_al_baqi_values
        ],
        "books": len(books),
        "book_bab_pairs": len(book_bab),
        "unassigned_babs": sum(record.source_record["bab"]["n"] == 0 for record in records),
        "exact_duplicate_text_groups": sum(count > 1 for count in text_counts.values()),
        "records_in_exact_duplicate_text_groups": sum(count for count in text_counts.values() if count > 1),
        "empty_text_records": sum(not record.text.strip() for record in records),
        "empty_text_plain_records": sum(not record.text_plain.strip() for record in records),
        "source_record_preserved_for_every_passage": all(
            isinstance(record.source_record, dict) for record in records
        ),
        "isnad_and_matn": isnad_matn[(True, True)],
        "isnad_only": isnad_matn[(True, False)],
        "matn_only": isnad_matn[(False, True)],
        "neither_isnad_nor_matn": isnad_matn[(False, False)],
        "matn_methods": dict(split_methods),
        "matn_confidence": {str(key): value for key, value in confidences.items()},
        "reference_record_counts": dict(reference_counts),
        "text_sha256_verified": all(
            record.content_sha256 == _sha256(record.text.encode("utf-8")) for record in records
        ),
    }
