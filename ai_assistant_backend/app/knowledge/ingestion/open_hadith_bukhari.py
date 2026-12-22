from __future__ import annotations

import gzip
import hashlib
import json
import re
import zipfile
from collections import Counter
from dataclasses import dataclass
from pathlib import Path
from typing import Any


RELEASE_VERSION = "0.1.0"
COLLECTION = "bukhari"
EXPECTED_RECORDS = 7481
REPOSITORY_URL = "https://github.com/samt-qa/open-hadith-data"
RELEASE_URL = f"{REPOSITORY_URL}/releases/tag/v{RELEASE_VERSION}"
DATA_PATH = "jsonl/bukhari.jsonl.gz"
MANIFEST_PATH = "manifest.json"
EXPECTED_ARCHIVE_SHA256 = "7d3a5f32f9a509affbb6921b8bbeaf589261e844a1e9db2a2779ea7797f20d7d"
EXPECTED_DATA_SHA256 = "11e7a61b60b6745f959b1f11ab639515256810ea911b3b45a267c87a2f0db497"

# Reported by the Mujahid team lead as an oral permission from the repository
# owners, conditional on attribution. This is deliberately not described as a
# written license or as a CC BY license for the underlying hadith text.
RIGHTS_NOTE = (
    "Reuse permission was reported orally by the Mujahid project team lead as granted by the "
    "open-hadith-data repository owners, conditional on attribution. No written license or "
    "permission document was supplied. Attribute samt-qa and open-hadith-data, cite the "
    "repository and release v0.1.0. The repository's CC BY 4.0 applies to project-produced "
    "documentation, curation, collation decisions and corrections as described in LICENSE-DATA; "
    "it is not asserted here as a license for the underlying edition text. The rights status "
    "records this reported oral permission and does not imply written terms were supplied."
)


class OpenHadithValidationError(ValueError):
    """The pinned Open Hadith Data release is incomplete or inconsistent."""


@dataclass(frozen=True)
class HadithRecord:
    source_id: str
    number: int
    text: str
    source_fields: dict[str, Any]
    passage_key: str
    content_sha256: str

    @property
    def locator(self) -> dict[str, Any]:
        method = self.source_fields.get("matn_method")
        return {
            "source": {
                "project": "open-hadith-data",
                "repository": REPOSITORY_URL,
                "release": f"v{RELEASE_VERSION}",
                "collection": COLLECTION,
                "record_id": self.source_id,
                "data_path": DATA_PATH,
                "data_sha256": EXPECTED_DATA_SHA256,
                "attribution": "open-hadith-data by samt-qa — " + REPOSITORY_URL + " — CC BY 4.0 (project material only)",
                "rights_note": RIGHTS_NOTE,
            },
            "number": self.number,
            "numbering_scheme": "Open Hadith Data v0.1.0 base-edition printed number; see numbers and refs",
            "numbers": self.source_fields.get("numbers"),
            "kitab": self.source_fields.get("kitab"),
            "bab": self.source_fields.get("bab"),
            "loc": self.source_fields.get("loc"),
            "edition": self.source_fields.get("edition"),
            "refs": self.source_fields.get("refs"),
            "isnad": self.source_fields.get("isnad"),
            "matn": self.source_fields.get("matn"),
            "matn_method": method,
            "matn_confidence": self.source_fields.get("matn_confidence"),
            "split_trusted_from_source": method == "source",
            "narrators": self.source_fields.get("narrators"),
            "source_metadata": {
                key: value for key, value in self.source_fields.items()
                if key not in {"numbers", "kitab", "bab", "loc", "edition", "refs", "isnad", "matn",
                               "matn_method", "matn_confidence", "narrators"}
            },
        }


@dataclass(frozen=True)
class ParsedBukhari:
    records: tuple[HadithRecord, ...]
    data_sha256: str
    manifest_sha256: str
    archive_sha256: str
    release_version: str = RELEASE_VERSION


def _sha256(payload: bytes) -> str:
    return hashlib.sha256(payload).hexdigest()


def _required_object(row: dict[str, Any], field: str, context: str) -> dict[str, Any]:
    value = row.get(field)
    if not isinstance(value, dict):
        raise OpenHadithValidationError(f"{context} has no object field {field}.")
    return value


def _parse_jsonl(raw_jsonl: bytes) -> tuple[HadithRecord, ...]:
    records: list[HadithRecord] = []
    seen_ids: set[str] = set()
    for line_number, raw_line in enumerate(raw_jsonl.splitlines(), start=1):
        if not raw_line:
            raise OpenHadithValidationError(f"Blank JSONL line at {line_number}.")
        try:
            row = json.loads(raw_line.decode("utf-8", errors="strict"))
        except (UnicodeDecodeError, json.JSONDecodeError):
            raise OpenHadithValidationError(f"Invalid UTF-8 JSON at line {line_number}.") from None
        if not isinstance(row, dict):
            raise OpenHadithValidationError(f"JSONL line {line_number} is not an object.")
        source_id = row.get("id")
        if not isinstance(source_id, str) or not re.fullmatch(r"bukhari:[1-9][0-9]*(?:\.[1-9][0-9]*)?", source_id):
            raise OpenHadithValidationError(f"Invalid original Bukhari id at line {line_number}.")
        if source_id in seen_ids:
            raise OpenHadithValidationError(f"Duplicate source id {source_id}.")
        seen_ids.add(source_id)
        if row.get("collection") != COLLECTION:
            raise OpenHadithValidationError(f"Unexpected collection at line {line_number}.")
        number = row.get("number")
        if isinstance(number, bool) or not isinstance(number, int) or number < 1:
            raise OpenHadithValidationError(f"Invalid primary number at line {line_number}.")
        id_number = int(source_id.split(":", 1)[1].split(".", 1)[0])
        if id_number != number:
            raise OpenHadithValidationError(f"Original id and primary number differ at line {line_number}.")
        text = row.get("text")
        if not isinstance(text, str) or not text.strip():
            raise OpenHadithValidationError(f"Missing or empty full text at line {line_number}.")
        numbers = _required_object(row, "numbers", source_id)
        kitab = _required_object(row, "kitab", source_id)
        bab = _required_object(row, "bab", source_id)
        edition = _required_object(row, "edition", source_id)
        refs = _required_object(row, "refs", source_id)
        if not isinstance(numbers.get("printed"), list):
            raise OpenHadithValidationError(f"{source_id} has no printed-number list.")
        if (not numbers["printed"] or any(isinstance(value, bool) or not isinstance(value, int)
                                           or value < 1 for value in numbers["printed"])
                or number not in numbers["printed"]):
            raise OpenHadithValidationError(f"{source_id} has invalid printed-number values.")
        if not isinstance(kitab.get("title"), str) or not kitab["title"].strip():
            raise OpenHadithValidationError(f"{source_id} has no book title.")
        bab_number = bab.get("n")
        bab_title = bab.get("title")
        if bab_number == 0:
            if bab_title is not None:
                raise OpenHadithValidationError(f"{source_id} has inconsistent unassigned bab data.")
        elif not isinstance(bab_number, int) or not isinstance(bab_title, str) or not bab_title.strip():
            raise OpenHadithValidationError(f"{source_id} has incomplete assigned bab data.")
        if row.get("edition", {}).get("shamela_id") != 1681:
            raise OpenHadithValidationError(f"{source_id} does not identify the pinned Shamela 1681 edition.")
        locations = row.get("loc")
        if (not isinstance(locations, list) or not locations
                or any(not isinstance(item, dict)
                       or any(isinstance(item.get(field), bool) or not isinstance(item.get(field), int)
                              or item[field] < 1 for field in ("juz", "page"))
                       for item in locations)):
            raise OpenHadithValidationError(f"{source_id} has no location list.")

        # Keep every source field except the full text, which is stored verbatim
        # in source_passages.original_text. No Unicode normalization is applied.
        fields = {key: value for key, value in row.items() if key != "text"}
        records.append(HadithRecord(
            source_id=source_id,
            number=number,
            text=text,
            source_fields=fields,
            passage_key=f"open-hadith-data:v{RELEASE_VERSION}:{source_id}",
            content_sha256=_sha256(text.encode("utf-8")),
        ))
    if len(records) != EXPECTED_RECORDS:
        raise OpenHadithValidationError(f"Found {len(records)} records; expected {EXPECTED_RECORDS}.")
    return tuple(records)


def parse_release_bytes(archive: bytes) -> ParsedBukhari:
    archive_sha = _sha256(archive)
    if archive_sha != EXPECTED_ARCHIVE_SHA256:
        raise OpenHadithValidationError("Release archive SHA-256 does not match pinned v0.1.0.")
    try:
        import io
        with zipfile.ZipFile(io.BytesIO(archive)) as bundle:
            def entry_bytes(relative_path: str) -> bytes:
                matches = [entry for entry in bundle.namelist()
                           if entry == relative_path or entry.endswith("/" + relative_path)]
                if len(matches) != 1:
                    raise KeyError(relative_path)
                return bundle.read(matches[0])

            manifest_raw = entry_bytes(MANIFEST_PATH)
            compressed_data = entry_bytes(DATA_PATH)
    except (KeyError, zipfile.BadZipFile, OSError):
        raise OpenHadithValidationError("Release archive is missing manifest.json or the Bukhari JSONL file.") from None
    try:
        manifest = json.loads(manifest_raw.decode("utf-8", errors="strict"))
    except (UnicodeDecodeError, json.JSONDecodeError):
        raise OpenHadithValidationError("Release manifest is not valid UTF-8 JSON.") from None
    if not isinstance(manifest, dict):
        raise OpenHadithValidationError("Release manifest root must be an object.")
    if manifest.get("version") != RELEASE_VERSION or manifest.get("counts", {}).get(COLLECTION) != EXPECTED_RECORDS:
        raise OpenHadithValidationError("Manifest version or Bukhari count differs from the pinned release.")
    edition = manifest.get("editions", {}).get(COLLECTION, {})
    if edition.get("shamela_id") != 1681:
        raise OpenHadithValidationError("Manifest does not identify the expected Shamela 1681 base edition.")
    data_digest = _sha256(compressed_data)
    manifest_entry = manifest.get("files", {}).get(DATA_PATH, {})
    if not isinstance(manifest_entry, dict):
        raise OpenHadithValidationError("Manifest has no valid Bukhari JSONL file metadata.")
    if data_digest != EXPECTED_DATA_SHA256 or manifest_entry.get("sha256") != data_digest:
        raise OpenHadithValidationError("Compressed Bukhari JSONL hash differs from manifest or pinned release.")
    if manifest_entry.get("bytes") != len(compressed_data):
        raise OpenHadithValidationError("Compressed Bukhari JSONL byte length differs from manifest.")
    try:
        raw_jsonl = gzip.decompress(compressed_data)
    except (OSError, EOFError):
        raise OpenHadithValidationError("Bukhari JSONL gzip data is corrupt.") from None
    records = _parse_jsonl(raw_jsonl)
    return ParsedBukhari(records, data_digest, _sha256(manifest_raw), archive_sha)


def summarize_source(source: ParsedBukhari) -> dict[str, Any]:
    number_counts = Counter(record.number for record in source.records)
    split_methods = Counter(record.source_fields.get("matn_method") for record in source.records)
    confidences = Counter(record.source_fields.get("matn_confidence") for record in source.records)
    both = sum(bool(record.source_fields.get("isnad")) and bool(record.source_fields.get("matn"))
               for record in source.records)
    one = sum(bool(record.source_fields.get("isnad")) != bool(record.source_fields.get("matn"))
              for record in source.records)
    neither = len(source.records) - both - one
    book_numbers = {record.source_fields["kitab"]["n"] for record in source.records}
    book_bab_pairs = {(record.source_fields["kitab"]["n"], record.source_fields["bab"]["n"])
                      for record in source.records if record.source_fields["bab"]["n"] > 0}
    reference_counts = Counter(key for record in source.records
                               for key in (record.source_fields.get("refs") or {}))
    return {
        "records": len(source.records),
        "unique_ids": len({record.source_id for record in source.records}),
        "duplicate_number_groups": sum(count > 1 for count in number_counts.values()),
        "records_in_duplicate_number_groups": sum(count for count in number_counts.values() if count > 1),
        "number_range": [min(number_counts), max(number_counts)],
        "distinct_primary_numbers": len(number_counts),
        "missing_primary_numbers_in_range": max(number_counts) - min(number_counts) + 1 - len(number_counts),
        "explicit_subnumber_records": sum("sub" in (record.source_fields.get("numbers") or {})
                                           for record in source.records),
        "books": len(book_numbers),
        "distinct_book_bab_pairs": len(book_bab_pairs),
        "records_with_unassigned_bab": sum((record.source_fields.get("bab") or {}).get("n") == 0
                                            for record in source.records),
        "reference_record_counts": dict(reference_counts),
        "isnad_and_matn": both,
        "exactly_one_of_isnad_matn": one,
        "neither_isnad_nor_matn": neither,
        "matn_methods": dict(split_methods),
        "matn_confidence": {str(key): value for key, value in confidences.items()},
        "records_with_exact_text_duplicate": _duplicate_text_record_count(source.records),
    }


def _duplicate_text_record_count(records: tuple[HadithRecord, ...]) -> int:
    counts = Counter(record.text for record in records)
    return sum(count for count in counts.values() if count > 1)


def load_release_archive(path: Path) -> ParsedBukhari:
    try:
        archive = path.read_bytes()
    except OSError as exc:
        raise FileNotFoundError(f"Could not read release archive: {exc.filename or path}") from None
    return parse_release_bytes(archive)
