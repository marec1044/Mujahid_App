from __future__ import annotations

import hashlib
import json
import re
from dataclasses import dataclass
from pathlib import Path
from typing import Any


OPENITI_ID = "0676Nawawi.ArbacunaNawawiyya.Shamela0012836-ara1"
COMMIT = "6dca5e250b9e4405b93c4a5e73cfffdef5d7fef7"
REPOSITORY_URL = "https://github.com/OpenITI/0700AH"
RELATIVE_PATH = (
    "data/0676Nawawi/0676Nawawi.ArbacunaNawawiyya/"
    "0676Nawawi.ArbacunaNawawiyya.Shamela0012836-ara1.mARkdown"
)
SOURCE_URL = f"https://raw.githubusercontent.com/OpenITI/0700AH/{COMMIT}/{RELATIVE_PATH}"
BLOB_URL = f"{REPOSITORY_URL}/blob/{COMMIT}/{RELATIVE_PATH}"
LICENSE_NAME = "Creative Commons Attribution-NonCommercial-ShareAlike 4.0 International (CC BY-NC-SA 4.0)"
LICENSE_URL = "https://creativecommons.org/licenses/by-nc-sa/4.0/"
EXPECTED_SOURCE_SHA256 = "bd24252bb5baa7175e504fc36536c62b9d797a662c1965a7ed520c8d79ba7431"
EXPECTED_SOURCE_BYTES = 36708
EXPECTED_HADITH_COUNT = 42
PREFACE_HEADING = "### | مقدمة المؤلف"
HADITH_HEADINGS = (
    "### | الحديث الأول", "### | الحديث الثاني", "### | الحديث الثالث", "### | الحديث الرابع",
    "### | الحديث الخامس", "### | الحديث السادس", "### | الحديث السابع", "### | الحديث الثامن",
    "### | الحديث التاسع", "### | الحديث العاشر", "### | الحديث الحادي عشر", "### | الحديث الثانى عشر",
    "### | الحديث الثالث عشر", "### | الحديث الرابع عشر", "### | الحديث الخامس عشر",
    "### | الحديث السادس عشر", "### | الحديث السابع عشر", "### | الحديث الثامن عشر",
    "### | الحديث التاسع عشر", "### | الحديث العشرون", "### | الحديث الحادي والعشرون",
    "### | الحديث الثانى والعشرون", "### | الحديث الثالث والعشرون", "### | الحديث الرابع والعشرون",
    "### | الحديث الخامس والعشرون", "### | الحديث السادس والعشرون", "### | الحديث السابع والعشرون",
    "### | الحديث الثامن والعشرون", "### | الحديث التاسع والعشرون", "### | الحديث الثلاثون",
    "### | الحديث الحادي والثلاثون", "### | الحديث الثاني والثلاثون", "### | الحديث الثالث والثلاثون",
    "### | الحديث الرابع والثلاثون", "### | الحديث الخامس والثلاثون", "### | الحديث السادس والثلاثون",
    "### | الحديث السابع والثلاثون", "### | الحديث الثامن والثلاثون", "### | الحديث التاسع والثلاثون",
    "### | الحديث الأربعون", "### | الحديث الحادي والأربعون", "### | الحديث الثاني والأربعون",
)

RIGHTS_NOTE = (
    "The pinned OpenITI digital text is declared by OpenITI under CC BY-NC-SA 4.0. Attribution, "
    "non-commercial use, ShareAlike for adaptations, and indication of changes are required. "
    "This records the OpenITI corpus license only; it does not assert that the license clears "
    "every third-party right in the Shamela transcription or the modern print edition. OpenITI "
    "documentation says copyrighted editorial material is removed from modern editions, but "
    "edition-specific rights for this digitization have not been independently established. "
    "The standalone chapter on ضبط خفي ألفاظها is not present in this pinned file; no chapter is inferred or added."
)


class OpenITINawawiValidationError(ValueError):
    """The pinned OpenITI al-Arba'in al-Nawawiyya file is invalid or incomplete."""


@dataclass(frozen=True)
class SourceAssessment:
    statement: str
    line_number: int
    assessor_name: str | None
    associated_narration: int | None = None

    @property
    def reference(self) -> str:
        return f"{BLOB_URL}#L{self.line_number}"


@dataclass(frozen=True)
class ArbaeenUnit:
    unit_kind: str
    hadith_number: int | None
    heading: str
    text: str
    raw_bytes: bytes
    passage_key: str
    content_sha256: str
    source_start_line: int
    takhrij_lines: tuple[str, ...]
    assessment_statements: tuple[SourceAssessment, ...]

    @property
    def passage_type(self) -> str:
        return "preface" if self.unit_kind == "preface" else "hadith"

    @property
    def locator(self) -> dict[str, Any]:
        page_markers = re.findall(r"PageV[0-9]{2}P[0-9]{3}", self.text)
        milestone_markers = re.findall(r"ms[0-9]{2}", self.text)
        return {
            "source": {
                "project": "OpenITI",
                "repository": REPOSITORY_URL,
                "openiti_id": OPENITI_ID,
                "commit": COMMIT,
                "source_uri": SOURCE_URL,
                "blob_uri": BLOB_URL,
                "source_sha256": EXPECTED_SOURCE_SHA256,
                "source_bytes": EXPECTED_SOURCE_BYTES,
                "license": LICENSE_NAME,
                "license_uri": LICENSE_URL,
                "attribution": (
                    "OpenITI (Open Islamicate Texts Initiative), "
                    "0676Nawawi.ArbacunaNawawiyya.Shamela0012836-ara1, "
                    f"commit {COMMIT}"
                ),
                "rights_note": RIGHTS_NOTE,
            },
            "unit_kind": self.unit_kind,
            "hadith_number": self.hadith_number,
            "source_heading": self.heading,
            "source_start_line": self.source_start_line,
            "source_page_markers": page_markers,
            "source_milestone_markers": milestone_markers,
            "takhrij_lines_verbatim": list(self.takhrij_lines),
            "assessment_statements_verbatim": [
                {
                    "statement": item.statement,
                    "line_number": item.line_number,
                    "assessor_name": item.assessor_name,
                    "associated_narration": item.associated_narration,
                    "reference": item.reference,
                }
                for item in self.assessment_statements
            ],
            "standalone_lexical_chapter_present": False,
        }


@dataclass(frozen=True)
class ParsedArbaeen:
    units: tuple[ArbaeenUnit, ...]
    source_sha256: str
    source_bytes: int

    @property
    def hadith_units(self) -> tuple[ArbaeenUnit, ...]:
        return tuple(unit for unit in self.units if unit.unit_kind == "hadith")

    @property
    def assessments(self) -> tuple[tuple[ArbaeenUnit, SourceAssessment], ...]:
        return tuple(
            (unit, assessment)
            for unit in self.hadith_units
            for assessment in unit.assessment_statements
            if assessment.assessor_name is not None
        )


def _sha256(raw: bytes) -> str:
    return hashlib.sha256(raw).hexdigest()


def _is_arabic_text(text: str) -> bool:
    return any("\u0600" <= char <= "\u06ff" or "\u0750" <= char <= "\u077f"
               or "\u08a0" <= char <= "\u08ff" for char in text)


def _extract_source_lines(
    text: str, start_line: int, hadith_number: int | None
) -> tuple[tuple[str, ...], tuple[SourceAssessment, ...]]:
    takhrij: list[str] = []
    statements: list[SourceAssessment] = []
    for offset, raw_line in enumerate(text.splitlines(keepends=True)):
        line = raw_line.rstrip("\r\n")
        if "رواه" in line or "رويناه" in line:
            takhrij.append(raw_line)
        if "حديث حسن" not in line and "حديث صحيح" not in line and "حديث ضعيف" not in line:
            continue
        # Only name a grader when the source line explicitly names that person.
        assessor = "الترمذي" if "الترمذي" in line and "قال" in line else None
        statements.append(SourceAssessment(
            statement=raw_line,
            line_number=start_line + offset,
            assessor_name=assessor,
            # This grade follows the second narration in hadith 27, not the first.
            associated_narration=2 if hadith_number == 27 else None,
        ))
    return tuple(takhrij), tuple(statements)


def parse_source_bytes(raw: bytes) -> ParsedArbaeen:
    if len(raw) != EXPECTED_SOURCE_BYTES:
        raise OpenITINawawiValidationError(
            f"Source file is {len(raw)} bytes; expected {EXPECTED_SOURCE_BYTES}."
        )
    source_sha = _sha256(raw)
    if source_sha != EXPECTED_SOURCE_SHA256:
        raise OpenITINawawiValidationError("Source SHA-256 does not match the pinned OpenITI commit.")
    try:
        raw.decode("utf-8", errors="strict")
    except UnicodeDecodeError:
        raise OpenITINawawiValidationError("Source file is not valid UTF-8.") from None
    if b"\xef\xbf\xbd" in raw:
        raise OpenITINawawiValidationError("Source contains the UTF-8 replacement character.")

    expected_headings = (PREFACE_HEADING, *HADITH_HEADINGS)
    markers: list[tuple[int, int, str]] = []
    offset = 0
    for line_number, line in enumerate(raw.splitlines(keepends=True), start=1):
        core = line.rstrip(b"\r\n")
        if core.startswith(b"### | "):
            try:
                heading = core.decode("utf-8", errors="strict")
            except UnicodeDecodeError:
                raise OpenITINawawiValidationError("A section heading is not valid UTF-8.") from None
            markers.append((offset, line_number, heading))
        offset += len(line)
    actual_headings = tuple(item[2] for item in markers)
    if actual_headings != expected_headings:
        raise OpenITINawawiValidationError(
            "Expected one author preface followed by hadith headings 1–42 exactly once and in order."
        )

    units: list[ArbaeenUnit] = []
    for index, (start, start_line, heading) in enumerate(markers):
        end = markers[index + 1][0] if index + 1 < len(markers) else len(raw)
        section_raw = raw[start:end]
        text = section_raw.decode("utf-8", errors="strict")
        body = "".join(text.splitlines(keepends=True)[1:])
        if (not text.strip() or not body.strip() or not _is_arabic_text(body)
                or "\ufffd" in text):
            raise OpenITINawawiValidationError(f"Empty or malformed Arabic text in section {heading}.")
        unit_kind = "preface" if index == 0 else "hadith"
        number = None if index == 0 else index
        key = f"openiti:{OPENITI_ID}:{'preface' if number is None else f'hadith:{number:02d}'}"
        takhrij, statements = _extract_source_lines(text, start_line, number)
        units.append(ArbaeenUnit(
            unit_kind=unit_kind,
            hadith_number=number,
            heading=heading,
            text=text,
            raw_bytes=section_raw,
            passage_key=key,
            content_sha256=_sha256(section_raw),
            source_start_line=start_line,
            takhrij_lines=takhrij,
            assessment_statements=statements,
        ))

    if len(units) != 43 or len([u for u in units if u.unit_kind == "preface"]) != 1:
        raise OpenITINawawiValidationError("Expected exactly 43 units: one preface and 42 hadiths.")
    hadith_numbers = [unit.hadith_number for unit in units if unit.unit_kind == "hadith"]
    if hadith_numbers != list(range(1, EXPECTED_HADITH_COUNT + 1)):
        raise OpenITINawawiValidationError("Hadith numbering is incomplete, duplicated, or out of order.")
    if len({unit.passage_key for unit in units}) != len(units):
        raise OpenITINawawiValidationError("Source sections produced duplicate passage keys.")
    if any(not unit.takhrij_lines for unit in units if unit.unit_kind == "hadith"):
        raise OpenITINawawiValidationError("At least one hadith has no source/takhrij line in the pinned text.")
    if (sum(bool(unit.assessment_statements) for unit in units if unit.unit_kind == "hadith") != 14
            or sum(len(unit.assessment_statements) for unit in units if unit.unit_kind == "hadith") != 14):
        raise OpenITINawawiValidationError("Expected explicit grade phrases in 14 hadith units.")
    if len([item for unit in units for item in unit.assessment_statements
            if item.associated_narration == 2]) != 1:
        raise OpenITINawawiValidationError("Hadith 27's second-narration grade association is inconsistent.")
    if len([item for unit in units for item in unit.assessment_statements
            if item.assessor_name is not None]) != 6:
        raise OpenITINawawiValidationError("Expected six source statements naming their assessor explicitly.")
    return ParsedArbaeen(tuple(units), source_sha, len(raw))


def load_source_file(path: Path) -> ParsedArbaeen:
    try:
        raw = path.read_bytes()
    except OSError as exc:
        raise FileNotFoundError(f"Could not read OpenITI source file: {exc.filename or path}") from None
    return parse_source_bytes(raw)


def summarize_source(source: ParsedArbaeen) -> dict[str, Any]:
    hadiths = source.hadith_units
    return {
        "source_sha256": source.source_sha256,
        "source_bytes": source.source_bytes,
        "units": len(source.units),
        "prefaces": sum(unit.unit_kind == "preface" for unit in source.units),
        "hadiths": len(hadiths),
        "hadith_numbers": [unit.hadith_number for unit in hadiths],
        "unique_passage_keys": len({unit.passage_key for unit in source.units}),
        "empty_units": sum(not unit.text.strip() for unit in source.units),
        "hadiths_with_takhrij": sum(bool(unit.takhrij_lines) for unit in hadiths),
        "hadiths_with_explicit_grade_phrases": sum(bool(unit.assessment_statements) for unit in hadiths),
        "grade_statements": sum(len(unit.assessment_statements) for unit in hadiths),
        "attributed_assessment_rows": len(source.assessments),
        "hadith_27_grade_associated_narration": next(
            (item.associated_narration for unit in hadiths if unit.hadith_number == 27
             for item in unit.assessment_statements), None
        ),
        "standalone_lexical_chapter_present": False,
    }


def source_record_json(unit: ArbaeenUnit) -> dict[str, Any]:
    """Return source-local structure without normalizing the original text."""
    return {
        "unit_kind": unit.unit_kind,
        "hadith_number": unit.hadith_number,
        "heading": unit.heading,
        "text": unit.text,
        "takhrij_lines_verbatim": list(unit.takhrij_lines),
        "assessment_statements_verbatim": [
            {
                "statement": item.statement,
                "line_number": item.line_number,
                "assessor_name": item.assessor_name,
                "associated_narration": item.associated_narration,
            }
            for item in unit.assessment_statements
        ],
    }
