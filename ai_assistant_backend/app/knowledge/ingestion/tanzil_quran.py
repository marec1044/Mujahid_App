from __future__ import annotations

import hashlib
from dataclasses import dataclass
from pathlib import Path
from typing import Protocol


# Tanzil Uthmani Hafs v1.1 / Madani mushaf ayah counts, totaling 6,236.
EXPECTED_AYAH_COUNTS: tuple[int, ...] = (
    7, 286, 200, 176, 120, 165, 206, 75, 129, 109, 123, 111, 43, 52, 99, 128,
    111, 110, 98, 135, 112, 78, 118, 64, 77, 227, 93, 88, 69, 60, 34, 30,
    73, 54, 45, 83, 182, 88, 75, 85, 54, 53, 89, 59, 37, 35, 38, 29, 18, 45,
    60, 49, 62, 55, 78, 96, 29, 22, 24, 13, 14, 11, 11, 18, 12, 12, 30, 52,
    52, 44, 28, 28, 20, 56, 40, 31, 50, 40, 46, 42, 29, 19, 36, 25, 22, 17,
    19, 26, 30, 20, 15, 21, 11, 8, 8, 19, 5, 8, 8, 11, 11, 8, 3, 9, 5, 4,
    7, 3, 6, 3, 5, 4, 5, 6,
)
DEFAULT_EXPECTED_COUNTS = {index + 1: count for index, count in enumerate(EXPECTED_AYAH_COUNTS)}
EXPECTED_TOTAL_AYAHS = sum(EXPECTED_AYAH_COUNTS)
DEFAULT_SOURCE_PATH = Path("data/sources/quran/tanzil/quran-uthmani.txt")


class QuranSourceValidationError(ValueError):
    """The supplied Tanzil source file is malformed or incomplete."""


@dataclass(frozen=True)
class QuranVerse:
    surah_number: int
    ayah_number: int
    text: str
    content_sha256: str

    @property
    def passage_key(self) -> str:
        return f"{self.surah_number}:{self.ayah_number}"


@dataclass(frozen=True)
class ParsedQuran:
    verses: tuple[QuranVerse, ...]
    source_sha256: str


@dataclass(frozen=True)
class ImportSummary:
    source_sha256: str
    verses_seen: int
    verses_inserted: int = 0
    verses_updated: int = 0
    verses_skipped: int = 0
    dry_run: bool = True


class QuranRepository(Protocol):
    def import_quran(self, source: ParsedQuran) -> ImportSummary: ...


def _line_payload(raw_line: bytes) -> bytes:
    """Remove only the record delimiter, never characters from verse text."""
    if raw_line.endswith(b"\r\n"):
        return raw_line[:-2]
    if raw_line.endswith((b"\n", b"\r")):
        return raw_line[:-1]
    return raw_line


def parse_tanzil_bytes(
    raw: bytes,
    *,
    expected_counts: dict[int, int] | None = None,
) -> ParsedQuran:
    """Parse numbered Tanzil rows without normalizing any verse text."""
    counts = DEFAULT_EXPECTED_COUNTS if expected_counts is None else expected_counts
    if not raw:
        raise QuranSourceValidationError("The Tanzil source file is empty.")
    if raw.startswith(b"\xef\xbb\xbf"):
        raise QuranSourceValidationError("UTF-8 BOM is not expected; use the original UTF-8 Tanzil file.")

    verses: list[QuranVerse] = []
    for line_number, raw_line in enumerate(raw.splitlines(keepends=True), start=1):
        payload = _line_payload(raw_line)
        try:
            line = payload.decode("utf-8", errors="strict")
        except UnicodeDecodeError as exc:
            raise QuranSourceValidationError(
                f"Line {line_number} is not valid UTF-8 (byte offset {exc.start})."
            ) from None

        if line.startswith("#"):
            continue
        if not line:
            raise QuranSourceValidationError(f"Line {line_number} is blank; remove blank rows without editing verse text.")

        parts = line.split("|", 2)
        if len(parts) != 3:
            raise QuranSourceValidationError(
                f"Line {line_number} must use Tanzil format surah|ayah|text."
            )
        surah_raw, ayah_raw, text = parts
        if not (surah_raw.isascii() and surah_raw.isdecimal()):
            raise QuranSourceValidationError(f"Line {line_number} has an invalid surah number.")
        if not (ayah_raw.isascii() and ayah_raw.isdecimal()):
            raise QuranSourceValidationError(f"Line {line_number} has an invalid ayah number.")
        if not text or text.isspace():
            raise QuranSourceValidationError(f"Line {line_number} has an empty verse text.")

        surah_number = int(surah_raw)
        ayah_number = int(ayah_raw)
        if not 1 <= surah_number <= 114:
            raise QuranSourceValidationError(
                f"Line {line_number} has surah {surah_number}; valid surahs are 1 through 114."
            )
        maximum_ayahs = counts.get(surah_number)
        if maximum_ayahs is None or not 1 <= ayah_number <= maximum_ayahs:
            raise QuranSourceValidationError(
                f"Line {line_number} has invalid ayah {ayah_number} for surah {surah_number}."
            )

        verses.append(
            QuranVerse(
                surah_number=surah_number,
                ayah_number=ayah_number,
                text=text,
                content_sha256=hashlib.sha256(text.encode("utf-8")).hexdigest(),
            )
        )

    if not verses:
        raise QuranSourceValidationError("No numbered Tanzil verses were found in the source file.")

    observed: set[tuple[int, int]] = set()
    duplicates: list[str] = []
    actual_counts: dict[int, int] = {}
    actual_order: list[tuple[int, int]] = []
    for verse in verses:
        key = (verse.surah_number, verse.ayah_number)
        if key in observed and len(duplicates) < 10:
            duplicates.append(f"{key[0]}:{key[1]}")
        observed.add(key)
        actual_order.append(key)
        actual_counts[verse.surah_number] = actual_counts.get(verse.surah_number, 0) + 1

    errors: list[str] = []
    if duplicates:
        errors.append("duplicate verses: " + ", ".join(duplicates))

    missing: list[str] = []
    for surah_number, expected_ayahs in counts.items():
        for ayah_number in range(1, expected_ayahs + 1):
            if (surah_number, ayah_number) not in observed and len(missing) < 10:
                missing.append(f"{surah_number}:{ayah_number}")
        actual = actual_counts.get(surah_number, 0)
        if actual != expected_ayahs:
            errors.append(
                f"surah {surah_number} has {actual} rows; expected {expected_ayahs}"
            )
    if missing:
        errors.append("missing verses (first 10): " + ", ".join(missing))

    expected_order = [
        (surah_number, ayah_number)
        for surah_number, expected_ayahs in counts.items()
        for ayah_number in range(1, expected_ayahs + 1)
    ]
    if not duplicates and observed == set(expected_order) and actual_order != expected_order:
        errors.append("verses are not in canonical surah and ayah order")
    if len(verses) != sum(counts.values()):
        errors.append(f"file has {len(verses)} verse rows; expected {sum(counts.values())}")

    if errors:
        raise QuranSourceValidationError("Tanzil source validation failed: " + "; ".join(errors))

    return ParsedQuran(
        verses=tuple(verses),
        source_sha256=hashlib.sha256(raw).hexdigest(),
    )


def parse_tanzil_file(
    path: Path,
    *,
    expected_counts: dict[int, int] | None = None,
) -> ParsedQuran:
    try:
        raw = path.read_bytes()
    except FileNotFoundError:
        raise FileNotFoundError(
            f"Tanzil Quran source file not found: {path}. Add the original file at "
            "data/sources/quran/tanzil/quran-uthmani.txt."
        ) from None
    return parse_tanzil_bytes(raw, expected_counts=expected_counts)


def import_parsed_quran(
    source: ParsedQuran,
    *,
    repository: QuranRepository | None = None,
    dry_run: bool = True,
) -> ImportSummary:
    if dry_run:
        return ImportSummary(
            source_sha256=source.source_sha256,
            verses_seen=len(source.verses),
            dry_run=True,
        )
    if repository is None:
        raise ValueError("A database repository is required when dry_run is false.")
    return repository.import_quran(source)
