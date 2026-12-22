from __future__ import annotations

import hashlib
import io
import json
import re
import zipfile
from collections import Counter
from dataclasses import dataclass
from typing import Any


RELEASE_VERSION = "1.1.0"
REPOSITORY_URL = "https://github.com/Jaguar16/open-hadith-data"
RELEASE_URL = f"{REPOSITORY_URL}/releases/tag/v{RELEASE_VERSION}"
ARCHIVE_NAME = "collections-json.zip"
DATA_PATH = "hisn.json"
DATA_LICENSE_URL = f"{REPOSITORY_URL}/blob/v{RELEASE_VERSION}/DATA_LICENSE.md"
EXPECTED_ARCHIVE_SHA256 = "13ffb061ea3afbfb009c015d76daf4a5c131fa966574f77ab8c2841a019972d2"
EXPECTED_DATA_SHA256 = "551350e9db071366624d99afb33f52261e2ccff5880c7cbaae5b18163cc27d4e"
EXPECTED_DATA_BYTES = 315526
EXPECTED_CHAPTERS = 132
EXPECTED_DUAS = 268
PASSAGE_TYPE = "dhikr"

EXCLUDED_TRANSLATION_FIELDS = (
    "translation",
    "transliteration",
    "context_en",
    "context_transliteration",
)
RIGHTS_NOTE = (
    "Reuse permission from the Jaguar16/open-hadith-data repository owners was reported to Mujahid, "
    "conditional on attribution to the repository owners and non-commercial use. No written license "
    "or permission document is asserted here. This permission is recorded separately from any rights "
    "in the underlying book, the sunnah.com digital text, and its editorial/diacritic presentation; "
    "those underlying rights have not been independently cleared by this importer."
)


class HisnValidationError(ValueError):
    """The pinned Jaguar Hisn collection is malformed or differs from the audited release."""


def _sha256(raw: bytes) -> str:
    return hashlib.sha256(raw).hexdigest()


def _is_arabic(text: str) -> bool:
    return any("\u0600" <= char <= "\u06ff" or "\u0750" <= char <= "\u077f"
               or "\u08a0" <= char <= "\u08ff" for char in text)


@dataclass(frozen=True)
class HisnDua:
    source_id: str
    chapter_number: int
    chapter_title_ar: str
    text: str
    reference: str
    hisn_reference: str | None
    source_url: str
    source_record: dict[str, Any]
    collection_metadata: dict[str, Any]
    release_statistics: dict[str, Any]
    passage_key: str
    content_sha256: str

    @property
    def locator(self) -> dict[str, Any]:
        return {
            "source": {
                "project": "open-hadith-data",
                "repository": REPOSITORY_URL,
                "release": f"v{RELEASE_VERSION}",
                "collection": "hisn",
                "archive_name": ARCHIVE_NAME,
                "data_path": DATA_PATH,
                "archive_sha256": EXPECTED_ARCHIVE_SHA256,
                "data_sha256": EXPECTED_DATA_SHA256,
                "source_permission": RIGHTS_NOTE,
                "attribution": "Jaguar16/open-hadith-data, release v1.1.0",
                "source_rights_note": (
                    "The data-repository permission does not establish rights in the underlying "
                    "book or third-party digital text."
                ),
            },
            "chapter_number": self.chapter_number,
            "chapter_title_ar": self.chapter_title_ar,
            "dua_number": self.source_id,
            "reference": self.reference,
            "hisn_reference": self.hisn_reference,
            "source_url": self.source_url,
            "collection_metadata": self.collection_metadata,
            "release_statistics": self.release_statistics,
            # Preserve the source fields used by the Arabic collection. English
            # translation and transliteration fields are intentionally omitted.
            "source_record": self.source_record,
            "excluded_source_fields": list(EXCLUDED_TRANSLATION_FIELDS),
        }


@dataclass(frozen=True)
class ParsedHisn:
    duas: tuple[HisnDua, ...]
    chapters: tuple[dict[str, Any], ...]
    collection_metadata: dict[str, Any]
    release_statistics: dict[str, Any]
    archive_sha256: str
    data_sha256: str
    data_bytes: int
    release_version: str = RELEASE_VERSION


def _validate_and_build_dua(
    row: Any,
    chapters_by_number: dict[int, dict[str, Any]],
    collection_metadata: dict[str, Any],
    release_statistics: dict[str, Any],
    seen_ids: set[str],
    index: int,
) -> HisnDua:
    where = f"dua row {index}"
    if not isinstance(row, dict):
        raise HisnValidationError(f"{where} is not an object.")
    source_id = row.get("dua_number")
    # Keep source numbering as a string: release v1.1.0 includes `75a`.
    if not isinstance(source_id, str) or not re.fullmatch(r"[1-9][0-9]*[a-z]?", source_id):
        raise HisnValidationError(f"{where} has an invalid source dua_number.")
    if source_id in seen_ids:
        raise HisnValidationError(f"Duplicate source dua_number {source_id}.")
    seen_ids.add(source_id)

    chapter_number = row.get("chapter_number")
    if isinstance(chapter_number, bool) or not isinstance(chapter_number, int):
        raise HisnValidationError(f"{where} has an invalid chapter_number.")
    chapter = chapters_by_number.get(chapter_number)
    if chapter is None:
        raise HisnValidationError(f"{where} refers to unknown chapter {chapter_number}.")
    chapter_title = chapter.get("name_ar")
    if not isinstance(chapter_title, str) or not chapter_title.strip():
        raise HisnValidationError(f"Chapter {chapter_number} has no Arabic title.")

    text = row.get("text_ar")
    if not isinstance(text, str) or not text.strip() or not _is_arabic(text):
        raise HisnValidationError(f"{where} has missing, empty, or non-Arabic text_ar.")
    reference = row.get("reference")
    if not isinstance(reference, str) or not reference.strip():
        raise HisnValidationError(f"{where} has no collection reference.")
    source_url = row.get("url_source")
    if not isinstance(source_url, str) or not source_url.startswith("https://"):
        raise HisnValidationError(f"{where} has no HTTPS source URL.")
    hisn_reference = row.get("hisn_reference")
    if hisn_reference is not None and not isinstance(hisn_reference, str):
        raise HisnValidationError(f"{where} has an invalid hisn_reference.")

    source_record = {key: value for key, value in row.items() if key not in EXCLUDED_TRANSLATION_FIELDS}
    return HisnDua(
        source_id=source_id,
        chapter_number=chapter_number,
        chapter_title_ar=chapter_title,
        text=text,
        reference=reference,
        hisn_reference=hisn_reference,
        source_url=source_url,
        source_record=source_record,
        collection_metadata=collection_metadata,
        release_statistics=release_statistics,
        passage_key=f"jaguar16:hisn:v{RELEASE_VERSION}:{source_id}",
        content_sha256=_sha256(text.encode("utf-8")),
    )


def parse_data_bytes(
    raw: bytes,
    *,
    expected_sha256: str = EXPECTED_DATA_SHA256,
    expected_bytes: int = EXPECTED_DATA_BYTES,
    expected_chapters: int = EXPECTED_CHAPTERS,
    expected_duas: int = EXPECTED_DUAS,
    archive_sha256: str = EXPECTED_ARCHIVE_SHA256,
) -> ParsedHisn:
    actual_sha = _sha256(raw)
    if len(raw) != expected_bytes or actual_sha != expected_sha256:
        raise HisnValidationError("hisn.json byte length or SHA-256 differs from the pinned v1.1.0 file.")
    try:
        document = json.loads(raw.decode("utf-8", errors="strict"))
    except (UnicodeDecodeError, json.JSONDecodeError):
        raise HisnValidationError("hisn.json is not valid UTF-8 JSON.") from None
    if not isinstance(document, dict):
        raise HisnValidationError("hisn.json root must be an object.")
    collection = document.get("collection")
    chapters = document.get("chapters")
    rows = document.get("duas")
    stats = document.get("stats")
    if (not isinstance(collection, dict) or collection.get("id") != "hisn"
            or not isinstance(chapters, list) or not isinstance(rows, list)
            or not isinstance(stats, dict)):
        raise HisnValidationError("hisn.json is missing collection, chapters, duas, or stats.")
    collection_metadata = {
        key: collection.get(key)
        for key in ("id", "name_ar", "author_ar", "scraped_at")
    }
    if any(not isinstance(collection_metadata[key], str) or not collection_metadata[key]
           for key in ("name_ar", "author_ar", "scraped_at")):
        raise HisnValidationError("Collection Arabic title, author, or source timestamp is missing.")
    release_statistics = {
        "total_chapters": stats.get("total_chapters"),
        "total_duas": stats.get("total_duas"),
    }
    if (len(chapters) != expected_chapters or len(rows) != expected_duas
            or stats.get("total_chapters") != expected_chapters
            or stats.get("total_duas") != expected_duas):
        raise HisnValidationError("Chapter/dua counts differ from the pinned release statistics.")

    chapters_by_number: dict[int, dict[str, Any]] = {}
    for index, chapter in enumerate(chapters, start=1):
        if not isinstance(chapter, dict):
            raise HisnValidationError(f"Chapter row {index} is not an object.")
        number = chapter.get("chapter_number")
        if isinstance(number, bool) or not isinstance(number, int) or number in chapters_by_number:
            raise HisnValidationError(f"Chapter row {index} has an invalid or duplicate number.")
        title = chapter.get("name_ar")
        if not isinstance(title, str) or not title.strip() or not _is_arabic(title):
            raise HisnValidationError(f"Chapter {number} has no Arabic title.")
        chapters_by_number[number] = chapter
    if set(chapters_by_number) != set(range(1, expected_chapters + 1)):
        raise HisnValidationError("Chapter numbering is not complete from 1 through 132.")

    seen_ids: set[str] = set()
    duas = tuple(
        _validate_and_build_dua(
            row, chapters_by_number, collection_metadata, release_statistics, seen_ids, index
        )
        for index, row in enumerate(rows, start=1)
    )
    keys = [dua.passage_key for dua in duas]
    if len(set(keys)) != len(keys):
        raise HisnValidationError("Source rows produced duplicate stable passage keys.")
    return ParsedHisn(
        duas=duas,
        chapters=tuple(chapters),
        collection_metadata=collection_metadata,
        release_statistics=release_statistics,
        archive_sha256=archive_sha256,
        data_sha256=actual_sha,
        data_bytes=len(raw),
    )


def parse_archive_bytes(archive: bytes) -> ParsedHisn:
    archive_sha = _sha256(archive)
    if archive_sha != EXPECTED_ARCHIVE_SHA256:
        raise HisnValidationError("Release archive SHA-256 differs from the audited v1.1.0 archive.")
    try:
        with zipfile.ZipFile(io.BytesIO(archive)) as bundle:
            names = [name for name in bundle.namelist() if name == DATA_PATH or name.endswith("/" + DATA_PATH)]
            if len(names) != 1:
                raise HisnValidationError("Release archive must contain exactly one hisn.json file.")
            data = bundle.read(names[0])
    except (zipfile.BadZipFile, OSError):
        raise HisnValidationError("Release archive is corrupt or unreadable.") from None
    return parse_data_bytes(data, archive_sha256=archive_sha)


def load_archive(path: Any) -> ParsedHisn:
    try:
        raw = path.read_bytes()
    except OSError:
        raise FileNotFoundError(f"Could not read Jaguar release archive: {path}") from None
    return parse_archive_bytes(raw)


def summarize(source: ParsedHisn) -> dict[str, Any]:
    duas = source.duas
    chapters = Counter(dua.chapter_number for dua in duas)
    text_counts = Counter(dua.text for dua in duas)
    references = Counter(dua.reference for dua in duas)
    source_urls = Counter(dua.source_url for dua in duas)
    return {
        "release": f"v{source.release_version}",
        "chapters": len(source.chapters),
        "duas": len(duas),
        "unique_source_ids": len({dua.source_id for dua in duas}),
        "unique_passage_keys": len({dua.passage_key for dua in duas}),
        "chapters_with_duas": len(chapters),
        "dua_counts_by_chapter": dict(sorted(chapters.items())),
        "empty_arabic_text": sum(not dua.text.strip() for dua in duas),
        "missing_hisn_reference": sum(dua.hisn_reference is None or not dua.hisn_reference.strip() for dua in duas),
        "duplicate_source_references": sum(count > 1 for count in references.values()),
        "unique_source_references": len(references),
        "duplicate_source_urls": sum(count > 1 for count in source_urls.values()),
        "unique_source_urls": len(source_urls),
        "exact_duplicate_text_groups": sum(count > 1 for count in text_counts.values()),
        "rows_in_exact_duplicate_text_groups": sum(count for count in text_counts.values() if count > 1),
        "duplicate_text_ids": [
            [dua.source_id for dua in duas if dua.text == text]
            for text, count in text_counts.items() if count > 1
        ],
        "all_passage_keys_unique": len({dua.passage_key for dua in duas}) == len(duas),
        "all_text_hashes_verified": all(
            dua.content_sha256 == _sha256(dua.text.encode("utf-8")) for dua in duas
        ),
        "translations_or_transliterations_imported": False,
        "archive_sha256": source.archive_sha256,
        "data_sha256": source.data_sha256,
        "data_bytes": source.data_bytes,
    }
