"""Read-only Supabase corpus loader with an atomic, freshness-gated FTS5 cache."""
from __future__ import annotations

import asyncio
import hashlib
import json
import logging
import os
import re
import tempfile
import threading
import time
import uuid
from dataclasses import dataclass
from datetime import datetime, timezone
from enum import StrEnum
from pathlib import Path
from typing import Any, Callable, Iterable, Iterator, Protocol
from urllib.parse import urlparse

from app.knowledge.ingestion.supabase_rest import SupabaseKnowledgeRepository
from app.knowledge.query_understanding import QueryUnderstandingResult, UnderstoodQuestion
from app.knowledge.retrieval.local_retriever import LocalKnowledgeRetriever, RetrievalMethod, SearchHit, search_terms

logger = logging.getLogger(__name__)
_PAGE_MAX = 1000
_STATUSES = ("approved", "approved", "published")
_CACHE_PATH_LOCKS: dict[Path, threading.RLock] = {}
_CACHE_PATH_LOCKS_GUARD = threading.Lock()
_PASSAGE_SELECT = (
    "id,source_edition_id,passage_key,passage_type,language_code,original_text,locator,content_sha256,"
    "source_editions!inner(id,source_work_id,edition_key,edition_title,publisher,editor_or_verifier,"
    "publication_year,source_uri,license_name,license_uri,rights_status,review_status,publication_status,"
    "source_works!inner(id,title,original_title,author_display,language_code,work_type)),"
    "quran_passage_metadata(passage_id,source_edition_id,passage_type,surah_number,ayah_number),"
    "hadith_metadata(passage_id,source_edition_id,passage_type,numbering_scheme,hadith_number,"
    "alternate_numbers,book_reference,chapter_reference,narrator_text,"
    "hadith_assessments(id,assessor_name,grade,assessment_reference,assessment_edition_id,notes,assessed_at)),"
    "passage_taxonomies(taxonomy:taxonomies(id,code,label,parent_id,description))"
)
_SURAH_SELECT = "surah_number,name_arabic,name_transliteration,ayah_count,revelation_type,revelation_order"


def _cache_path_lock(path: Path) -> threading.RLock:
    """Serialize cache filesystem operations between provider instances in this process."""
    key = path.resolve()
    with _CACHE_PATH_LOCKS_GUARD:
        lock = _CACHE_PATH_LOCKS.get(key)
        if lock is None:
            lock = threading.RLock()
            _CACHE_PATH_LOCKS[key] = lock
        return lock


class RetrievalStatus(StrEnum):
    SUCCESS = "success"
    NO_RESULTS = "no_results"
    UNAVAILABLE = "unavailable"
    CACHE_ERROR = "cache_error"


@dataclass(frozen=True)
class RetrievalOptions:
    top_k: int = 10
    method: RetrievalMethod = RetrievalMethod.BM25
    work_types: frozenset[str] | None = None
    passage_types: frozenset[str] | None = None

    def __post_init__(self) -> None:
        if self.top_k < 1 or self.top_k > 100:
            raise ValueError("top_k must be between 1 and 100")


@dataclass(frozen=True)
class RetrievalResult:
    status: RetrievalStatus
    query: str
    hits: tuple[SearchHit, ...]
    candidate_count: int
    cache_age_seconds: float | None
    refresh_outcome: str
    failure_category: str | None = None
    requested_query_count: int = 1
    successful_query_count: int = 1
    partial_failure: bool = False
    query_candidate_counts: tuple[int | None, ...] = ()
    query_failure_categories: tuple[str | None, ...] = ()


RetrievalQuery = str | UnderstoodQuestion | QueryUnderstandingResult


@dataclass(frozen=True)
class RefreshReport:
    outcome: str
    records: int
    pages: int
    duration_seconds: float
    cache_sha256: str | None
    failure_category: str | None = None
    rejected: int = 0
    fts_probe_hits: int = 0


@dataclass(frozen=True)
class CacheDiagnostics:
    active: bool
    cache_age_seconds: float | None
    refreshed_at: str | None
    record_count: int
    cache_sha256: str | None
    last_outcome: str
    failure_category: str | None
    pages: int
    records: int


@dataclass(frozen=True)
class CloudRetrievalSettings:
    supabase_url: str
    secret_key: str
    cache_dir: Path
    page_size: int = 500
    request_timeout_seconds: float = 40.0

    def __post_init__(self) -> None:
        if not self.supabase_url or not self.secret_key:
            raise ValueError("SUPABASE_URL and SUPABASE_SECRET_KEY are required")
        if self.page_size < 1 or self.page_size > _PAGE_MAX:
            raise ValueError(f"page_size must be between 1 and {_PAGE_MAX}")
        if self.request_timeout_seconds <= 0:
            raise ValueError("request timeout must be positive")

    @classmethod
    def from_environment(cls, backend_root: Path) -> "CloudRetrievalSettings":
        raw_dir = os.getenv("KNOWLEDGE_CACHE_DIR", "").strip()
        cache_dir = Path(raw_dir).expanduser() if raw_dir else backend_root / ".cache" / "knowledge-retrieval"
        if raw_dir and not cache_dir.is_absolute():
            cache_dir = backend_root / cache_dir
        return cls(
            supabase_url=os.getenv("SUPABASE_URL", "").strip(),
            secret_key=os.getenv("SUPABASE_SECRET_KEY", "").strip(),
            cache_dir=cache_dir,
            page_size=int(os.getenv("KNOWLEDGE_CACHE_PAGE_SIZE", "500")),
            request_timeout_seconds=float(os.getenv("KNOWLEDGE_RETRIEVAL_TIMEOUT_SECONDS", "40")),
        )


class CloudPageRepository(Protocol):
    def read_page(self, resource: str, *, params: dict[str, str], exact_count: bool = False) -> Any: ...
    def close(self) -> None: ...


@dataclass
class CloudReadStats:
    pages: int = 0
    records: int = 0
    rejected: int = 0


class CloudRecordValidationError(ValueError):
    """ValueError-compatible validation failure with safe, static diagnostics."""

    def __init__(self, rule_id: str, field: str, expected: str, actual_category: str, message: str):
        super().__init__(message)
        self.rule_id = rule_id
        self.field = field
        self.expected = expected
        self.actual_category = actual_category


def _actual_category(value: Any) -> str:
    if value is None:
        return "null"
    if isinstance(value, list):
        return f"list_length_{len(value)}"
    if isinstance(value, dict):
        return "object"
    if isinstance(value, str):
        return "string_empty" if not value else "string"
    if isinstance(value, bool):
        return "boolean"
    if isinstance(value, int):
        return "integer"
    if isinstance(value, float):
        return "number"
    return type(value).__name__


def _validation_error(rule_id: str, field: str, expected: str, actual: Any, message: str) -> CloudRecordValidationError:
    return CloudRecordValidationError(rule_id, field, expected, _actual_category(actual), message)


def _one_relation(value: Any, name: str, *, required: bool) -> dict[str, Any] | None:
    if value is None and not required:
        return None
    if isinstance(value, list):
        if not value and not required:
            return None
        if len(value) != 1:
            raise _validation_error("RELATION_CARDINALITY", name, "exactly_one_object", value,
                                    f"{name} relation expected exactly one object")
        value = value[0]
    if not isinstance(value, dict):
        raise _validation_error("RELATION_SHAPE", name, "object", value,
                                f"{name} relation is missing or malformed")
    return value


def normalize_cloud_passage(row: dict[str, Any], surahs: dict[int, dict[str, Any]]) -> dict[str, Any]:
    """Validate relationships/statuses without altering source text."""
    passage_id = row.get("id")
    edition = _one_relation(row.get("source_editions"), "source_editions", required=True)
    work = _one_relation(edition.get("source_works"), "source_works", required=True)
    if not all(isinstance(value, str) and value for value in (passage_id, row.get("source_edition_id"), row.get("passage_key"))):
        field = next((name for name, value in (("id", passage_id), ("source_edition_id", row.get("source_edition_id")),
                                               ("passage_key", row.get("passage_key")))
                      if not isinstance(value, str) or not value), "identity")
        raise _validation_error("PASSAGE_IDENTITY_REQUIRED", field, "non_empty_string", row.get(field),
                                "passage identity fields are incomplete")
    if not isinstance(row.get("original_text"), str) or not row["original_text"].strip():
        raise _validation_error("PASSAGE_TEXT_REQUIRED", "original_text", "non_blank_string", row.get("original_text"),
                                "passage original_text is missing or blank")
    content_hash = row.get("content_sha256")
    if content_hash is not None:
        # Importers hash the exact original_text UTF-8 bytes. OpenITI parsers hash
        # the source section bytes and strict-decode those same bytes as UTF-8;
        # other importers hash their final text.encode("utf-8") value. No Unicode
        # normalization or newline conversion belongs in this check.
        if not isinstance(content_hash, str) or not re.fullmatch(r"[0-9A-Fa-f]{64}", content_hash):
            raise _validation_error("PASSAGE_HASH_FORMAT", "content_sha256", "64_hex_characters_or_null", content_hash,
                                    "passage content_sha256 is malformed")
        expected_hash = hashlib.sha256(row["original_text"].encode("utf-8")).hexdigest()
        if content_hash.lower() != expected_hash:
            raise CloudRecordValidationError(
                "PASSAGE_HASH_MISMATCH", "content_sha256", "sha256_of_original_text_utf8", "digest_mismatch",
                "passage content_sha256 does not match original_text",
            )
    if edition.get("id") != row["source_edition_id"]:
        raise _validation_error("PASSAGE_EDITION_ID_MISMATCH", "source_edition_id", "same_id_as_embedded_edition", "id_mismatch",
                                "passage-to-edition identity mismatch")
    if edition.get("source_work_id") != work.get("id"):
        raise _validation_error("EDITION_WORK_ID_MISMATCH", "source_work_id", "same_id_as_embedded_work", "id_mismatch",
                                "edition-to-work identity mismatch")
    if (edition.get("rights_status"), edition.get("review_status"), edition.get("publication_status")) != _STATUSES:
        raise _validation_error("EDITION_INELIGIBLE", "rights_status/review_status/publication_status",
                                "approved/approved/published", "status_tuple_mismatch",
                                "database returned an ineligible edition despite query filters")
    for value in (edition.get("id"), edition.get("source_work_id"), work.get("id"), work.get("work_type"), row.get("passage_type")):
        if not isinstance(value, str) or not value:
            raise _validation_error("SOURCE_METADATA_REQUIRED", "edition.id/source_work_id/work.id/work_type/passage_type",
                                    "non_empty_string", "missing_or_wrong_type", "required source metadata is incomplete")

    quran_meta = _one_relation(row.get("quran_passage_metadata"), "quran_passage_metadata", required=False)
    hadith_meta = _one_relation(row.get("hadith_metadata"), "hadith_metadata", required=False)
    if row["passage_type"] == "quran" and quran_meta is None:
        raise _validation_error("QURAN_METADATA_REQUIRED", "quran_passage_metadata", "exactly_one_matching_record",
                                "no_related_record", "Quran passage has no Quran metadata")
    if quran_meta:
        if quran_meta.get("source_edition_id") != edition["id"]:
            raise _validation_error("QURAN_EDITION_ID_MISMATCH", "quran_passage_metadata.source_edition_id",
                                    "same_id_as_passage_edition", "id_mismatch", "Quran metadata edition mismatch")
        if quran_meta.get("passage_id") != passage_id:
            raise _validation_error("QURAN_PASSAGE_ID_MISMATCH", "quran_passage_metadata.passage_id",
                                    "same_id_as_passage", "id_mismatch", "Quran metadata passage mismatch")
        if row["passage_type"] != "quran" or quran_meta.get("passage_type") != "quran":
            raise _validation_error("QURAN_PASSAGE_TYPE_MISMATCH", "passage_type/quran_passage_metadata.passage_type",
                                    "quran", "type_mismatch", "Quran metadata passage type mismatch")
    if hadith_meta:
        if hadith_meta.get("source_edition_id") != edition["id"]:
            raise _validation_error("HADITH_EDITION_ID_MISMATCH", "hadith_metadata.source_edition_id",
                                    "same_id_as_passage_edition", "id_mismatch", "hadith metadata edition mismatch")
        if hadith_meta.get("passage_id") != passage_id:
            raise _validation_error("HADITH_PASSAGE_ID_MISMATCH", "hadith_metadata.passage_id",
                                    "same_id_as_passage", "id_mismatch", "hadith metadata passage mismatch")
        if row["passage_type"] != "hadith" or hadith_meta.get("passage_type") != "hadith":
            raise _validation_error("HADITH_PASSAGE_TYPE_MISMATCH", "passage_type/hadith_metadata.passage_type",
                                    "hadith", "type_mismatch", "hadith metadata passage type mismatch")
    quran_surah = None
    if quran_meta:
        quran_surah = surahs.get(quran_meta.get("surah_number"))
        if quran_surah is None:
            raise _validation_error("QURAN_SURAH_NOT_FOUND", "quran_passage_metadata.surah_number",
                                    "integer_matching_quran_surahs", _actual_category(quran_meta.get("surah_number")),
                                    "Quran metadata has no matching surah record")
    hadith_assessments = (hadith_meta or {}).get("hadith_assessments") or []
    if not isinstance(hadith_assessments, list) or any(not isinstance(item, dict) for item in hadith_assessments):
        raise _validation_error("HADITH_ASSESSMENTS_SHAPE", "hadith_metadata.hadith_assessments", "list_of_objects",
                                hadith_assessments, "hadith assessment relation is malformed")
    taxonomy_links = row.get("passage_taxonomies") or []
    if not isinstance(taxonomy_links, list):
        raise _validation_error("TAXONOMY_LINKS_SHAPE", "passage_taxonomies", "list_of_objects", taxonomy_links,
                                "passage taxonomy relation is malformed")
    for link in taxonomy_links:
        if not isinstance(link, dict) or not isinstance(link.get("taxonomy"), dict):
            raise _validation_error("TAXONOMY_LINK_SHAPE", "passage_taxonomies[].taxonomy", "object", link,
                                    "passage taxonomy is incomplete")
        taxonomy = link["taxonomy"]
        if not all(isinstance(taxonomy.get(field), str) and taxonomy[field] for field in ("id", "code", "label")):
            raise _validation_error("TAXONOMY_IDENTITY_REQUIRED", "taxonomy.id/code/label", "non_empty_strings",
                                    "missing_or_wrong_type", "taxonomy identity metadata is incomplete")

    return {
        "passage": {key: row.get(key) for key in (
            "id", "source_edition_id", "passage_key", "passage_type", "language_code",
            "original_text", "locator", "content_sha256",
        )},
        "edition": {key: edition.get(key) for key in (
            "id", "source_work_id", "edition_key", "edition_title", "publisher", "editor_or_verifier",
            "publication_year", "source_uri", "license_name", "license_uri", "rights_status",
            "review_status", "publication_status",
        )},
        "work": {key: work.get(key) for key in (
            "id", "title", "original_title", "author_display", "language_code", "work_type",
        )},
        "quran_metadata": quran_meta,
        "quran_surah": quran_surah,
        "hadith_metadata": {key: value for key, value in (hadith_meta or {}).items() if key != "hadith_assessments"} or None,
        "hadith_assessments": hadith_assessments,
        "taxonomies": taxonomy_links,
    }


class SupabaseCloudCorpusReader:
    """Streams only DB-filtered eligible passage pages into bounded memory."""

    def __init__(self, repository: CloudPageRepository, *, page_size: int = 500):
        if not 1 <= page_size <= _PAGE_MAX:
            raise ValueError(f"page_size must be between 1 and {_PAGE_MAX}")
        self._repository = repository
        self._page_size = page_size
        self.stats = CloudReadStats()

    @staticmethod
    def _eligibility_params() -> dict[str, str]:
        return {
            "source_editions.rights_status": "eq.approved",
            "source_editions.review_status": "eq.approved",
            "source_editions.publication_status": "eq.published",
        }

    def _read_surahs(self) -> dict[int, dict[str, Any]]:
        base = {"select": _SURAH_SELECT, "order": "surah_number.asc", "limit": "1"}
        first_count = self._repository.read_page("quran_surahs", params=base, exact_count=True).total_count
        if first_count is None:
            raise ValueError("quran_surahs exact count unavailable")
        surahs: dict[int, dict[str, Any]] = {}
        cursor: int | None = None
        while len(surahs) < first_count:
            params = dict(base)
            params["limit"] = str(min(self._page_size, 500))
            if cursor is not None:
                params["surah_number"] = f"gt.{cursor}"
            rows = self._repository.read_page("quran_surahs", params=params).rows
            if not rows or len(rows) > min(self._page_size, 500):
                raise ValueError("quran_surahs pagination ended before the advertised count")
            for row in rows:
                number = row.get("surah_number")
                if not isinstance(number, int) or isinstance(number, bool) or number in surahs:
                    raise ValueError("quran_surahs has invalid or duplicate identifiers")
                if cursor is not None and number <= cursor:
                    raise ValueError("quran_surahs pagination is out of order")
                surahs[number] = row
                cursor = number
        final_count = self._repository.read_page("quran_surahs", params=base, exact_count=True).total_count
        if final_count != first_count or len(surahs) != first_count:
            raise ValueError("quran_surahs changed during refresh")
        return surahs

    def iter_eligible_records(self) -> Iterator[dict[str, Any]]:
        self.stats = CloudReadStats()
        surahs = self._read_surahs()
        base = {
            "select": _PASSAGE_SELECT,
            "order": "id.asc",
            "limit": "1",
            **self._eligibility_params(),
        }
        first_count = self._repository.read_page("source_passages", params=base, exact_count=True).total_count
        if first_count is None:
            raise ValueError("exact eligible passage count unavailable")
        cursor: str | None = None
        seen: set[str] = set()
        while self.stats.records < first_count:
            params = dict(base)
            params["limit"] = str(self._page_size)
            if cursor is not None:
                params["id"] = f"gt.{cursor}"
            page = self._repository.read_page("source_passages", params=params)
            self.stats.pages += 1
            if not page.rows or len(page.rows) > self._page_size:
                raise ValueError("bounded pagination ended before the advertised eligible count")
            if self.stats.records + len(page.rows) > first_count:
                raise ValueError("pagination returned more passages than its exact count")
            for row in page.rows:
                try:
                    normalized = normalize_cloud_passage(row, surahs)
                except CloudRecordValidationError as exc:
                    self.stats.rejected += 1
                    if self.stats.rejected == 1:
                        logger.error(
                            "knowledge record rejected table=source_passages page=%d rule=%s field=%s expected=%s actual_category=%s",
                            self.stats.pages, exc.rule_id, exc.field, exc.expected, exc.actual_category,
                        )
                    else:
                        logger.error("knowledge record rejected category=record_validation pages=%d", self.stats.pages)
                    raise
                passage_id = normalized["passage"]["id"]
                if passage_id in seen or (cursor is not None and passage_id <= cursor):
                    raise ValueError("duplicate or out-of-order passage ID during keyset pagination")
                seen.add(passage_id)
                cursor = passage_id
                self.stats.records += 1
                yield normalized
        final_count = self._repository.read_page("source_passages", params=base, exact_count=True).total_count
        if final_count != first_count or self.stats.records != first_count:
            raise ValueError("eligible corpus changed during refresh; staging cache rejected")


def _sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as file:
        for block in iter(lambda: file.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def _iter_jsonl(path: Path) -> Iterator[dict[str, Any]]:
    with path.open("r", encoding="utf-8", newline="") as file:
        for line_number, line in enumerate(file, 1):
            try:
                value = json.loads(line)
            except json.JSONDecodeError as exc:
                raise ValueError(f"cache JSONL is invalid at line {line_number}") from exc
            if not isinstance(value, dict):
                raise ValueError(f"cache JSONL record {line_number} is not an object")
            yield value


def _cached_record_to_row(record: dict[str, Any]) -> dict[str, Any]:
    passage, edition, work = record.get("passage"), record.get("edition"), record.get("work")
    if not all(isinstance(item, dict) for item in (passage, edition, work)):
        raise ValueError("cache record has malformed passage, edition, or work object")
    row = dict(passage)
    row["source_editions"] = {**edition, "source_works": work}
    row["quran_passage_metadata"] = record.get("quran_metadata")
    hadith = record.get("hadith_metadata")
    if hadith is not None:
        if not isinstance(hadith, dict):
            raise ValueError("cache hadith metadata is malformed")
        row["hadith_metadata"] = {**hadith, "hadith_assessments": record.get("hadith_assessments")}
    else:
        row["hadith_metadata"] = None
    row["passage_taxonomies"] = record.get("taxonomies")
    return row


def _validate_cached_corpus(path: Path, expected_count: int) -> None:
    """Re-run Cloud normalization invariants over a disk cache before indexing it."""
    surahs: dict[int, dict[str, Any]] = {}
    count = 0
    for record in _iter_jsonl(path):
        count += 1
        if record.get("passage", {}).get("passage_type") != "quran":
            continue
        metadata = record.get("quran_metadata")
        surah = record.get("quran_surah")
        if not isinstance(metadata, dict) or not isinstance(surah, dict):
            # The canonical normalizer below will report missing/invalid Quran metadata.
            continue
        number = metadata.get("surah_number")
        if not isinstance(number, int) or isinstance(number, bool) or surah.get("surah_number") != number:
            raise ValueError("cache Quran metadata and surah identity do not match")
        previous = surahs.get(number)
        if previous is not None and previous != surah:
            raise ValueError("cache contains inconsistent repeated surah metadata")
        surahs[number] = surah
    if count != expected_count:
        raise ValueError("cache JSONL count does not match its manifest")

    previous_id: str | None = None
    validated = 0
    for record in _iter_jsonl(path):
        normalized = normalize_cloud_passage(_cached_record_to_row(record), surahs)
        if normalized != record:
            raise ValueError("cache record is not in canonical validated form")
        passage_id = normalized["passage"]["id"]
        if previous_id is not None and passage_id <= previous_id:
            raise ValueError("cache passage IDs are duplicate or out of order")
        previous_id = passage_id
        validated += 1
    if validated != expected_count:
        raise ValueError("cache validation count does not match its manifest")


def _validate_corpus_file(path: Path, expected_hash: str, expected_count: int) -> None:
    """Independently reopen a finished corpus and validate its stored bytes and records."""
    if not path.is_file():
        raise ValueError("candidate corpus file is missing")
    if _sha256_file(path) != expected_hash:
        raise ValueError("candidate corpus file hash mismatch")
    _validate_cached_corpus(path, expected_count)


def _probe_retriever_against_corpus(retriever: LocalKnowledgeRetriever, path: Path) -> int:
    """Prove the final retriever can find a term from an actual final-corpus record."""
    record = next(_iter_jsonl(path), None)
    if record is None:
        return 0
    passage = record.get("passage")
    if not isinstance(passage, dict) or not isinstance(passage.get("id"), str):
        return 0
    passage_id = passage["id"]
    for term in search_terms(str(passage.get("original_text") or ""), query=True):
        if passage_id not in retriever.candidate_matches(term, (passage_id,)):
            continue
        result = retriever.search(term, method=RetrievalMethod.BM25, top_k=1)
        if result.hits:
            return len(result.hits)
    return 0


class CloudKnowledgeRetrievalProvider:
    """Refresh Cloud once per provider session, then search the local snapshot."""

    def __init__(
        self,
        settings: CloudRetrievalSettings,
        repository_factory: Callable[[], CloudPageRepository],
    ):
        self._settings = settings
        self._repository_factory = repository_factory
        self._lock = asyncio.Lock()
        self._cache_path_lock = _cache_path_lock(settings.cache_dir)
        self._loaded = False
        self._session_refresh_attempted = False
        self._retriever: LocalKnowledgeRetriever | None = None
        self._manifest: dict[str, Any] | None = None
        self._last_outcome = "not_started"
        self._last_failure: str | None = None
        self._last_refresh_pages = 0
        self._last_refresh_records = 0
        self._last_refresh_rejected = 0
        settings.cache_dir.mkdir(parents=True, exist_ok=True)

    @property
    def active_cache_path(self) -> Path | None:
        if not self._manifest:
            return None
        return self._settings.cache_dir / self._manifest["filename"]

    def _load_cache_sync(self) -> None:
        with self._cache_path_lock:
            self._load_cache_locked_sync()

    def _load_cache_locked_sync(self) -> None:
        if self._loaded:
            return
        self._loaded = True
        self._clean_orphaned_cache_temp_files()
        status_path = self._settings.cache_dir / "status.json"
        if status_path.exists():
            try:
                status = json.loads(status_path.read_text(encoding="utf-8"))
                self._last_outcome = str(status.get("outcome", "unknown"))
                self._last_failure = status.get("failure_category")
                self._last_refresh_pages = int(status.get("pages", 0))
                self._last_refresh_records = int(status.get("records", 0))
                self._last_refresh_rejected = int(status.get("rejected", 0))
            except (OSError, ValueError, TypeError):
                self._last_outcome = "diagnostic_state_invalid"

        for manifest_name in ("active.json", "previous.json"):
            path = self._settings.cache_dir / manifest_name
            if not path.exists():
                continue
            try:
                manifest = json.loads(path.read_text(encoding="utf-8"))
                if not isinstance(manifest, dict) or manifest.get("format_version") != 1:
                    raise ValueError("unsupported cache manifest")
                filename = manifest["filename"]
                if not isinstance(filename, str) or Path(filename).name != filename:
                    raise ValueError("invalid cache filename")
                expected_count = manifest.get("record_count")
                expected_hash = manifest.get("sha256")
                refreshed_at = manifest.get("refreshed_at")
                if (not isinstance(expected_count, int) or isinstance(expected_count, bool) or expected_count < 0
                        or not isinstance(expected_hash, str) or not re.fullmatch(r"[0-9a-f]{64}", expected_hash)
                        or manifest.get("eligibility") != [
                            "rights_status=approved", "review_status=approved", "publication_status=published"
                        ]):
                    raise ValueError("cache manifest integrity fields are invalid")
                try:
                    refreshed = datetime.fromisoformat(refreshed_at)
                except (TypeError, ValueError):
                    raise ValueError("cache manifest timestamp is invalid") from None
                if refreshed.tzinfo is None:
                    raise ValueError("cache manifest timestamp has no timezone")
                probe_count = manifest.get("fts_probe_hits")
                if not isinstance(probe_count, int) or isinstance(probe_count, bool) or probe_count < 1:
                    raise ValueError("cache manifest FTS probe is missing")
                corpus_path = self._settings.cache_dir / filename
                if not corpus_path.is_file() or _sha256_file(corpus_path) != expected_hash:
                    raise ValueError("cache file hash mismatch")
                _validate_cached_corpus(corpus_path, expected_count)
                retriever = LocalKnowledgeRetriever(_iter_jsonl(corpus_path))
                if retriever.document_count != expected_count or retriever.probe_indexed_term() < 1:
                    retriever.close()
                    raise ValueError("cache FTS index failed validation")
                self._retriever, self._manifest = retriever, manifest
                return
            except Exception as exc:
                logger.warning("knowledge cache recovery rejected manifest=%s category=%s", manifest_name, type(exc).__name__)
        self._retriever = None
        self._manifest = None

    def _clean_orphaned_cache_temp_files(self) -> None:
        """Remove inactive temporary artifacts while holding the in-process path lock."""
        patterns = (".staging-*.jsonl", ".active.json.*.tmp", ".previous.json.*.tmp", ".status.json.*.tmp")
        for pattern in patterns:
            for path in self._settings.cache_dir.glob(pattern):
                try:
                    path.unlink()
                except FileNotFoundError:
                    pass
                except OSError as exc:
                    logger.warning("orphaned knowledge cache temporary file retained category=%s", type(exc).__name__)

    def _write_json_atomic(self, name: str, payload: dict[str, Any]) -> None:
        directory = self._settings.cache_dir
        fd, temp_name = tempfile.mkstemp(prefix=f".{name}.", suffix=".tmp", dir=directory)
        try:
            with os.fdopen(fd, "w", encoding="utf-8", newline="\n") as file:
                json.dump(payload, file, ensure_ascii=False, separators=(",", ":"))
                file.write("\n")
                file.flush()
                os.fsync(file.fileno())
            os.replace(temp_name, directory / name)
        finally:
            try:
                os.unlink(temp_name)
            except FileNotFoundError:
                pass

    def _write_staging_corpus(self, reader: SupabaseCloudCorpusReader, stage: Path) -> tuple[int, str]:
        digest = hashlib.sha256()
        records = 0
        with stage.open("wb") as file:
            for record in reader.iter_eligible_records():
                line = (json.dumps(record, ensure_ascii=False, separators=(",", ":")) + "\n").encode("utf-8")
                file.write(line)
                digest.update(line)
                records += 1
            file.flush()
            os.fsync(file.fileno())
        return records, digest.hexdigest()

    def _write_json_candidate(self, name: str, payload: dict[str, Any]) -> Path:
        directory = self._settings.cache_dir
        fd, temp_name = tempfile.mkstemp(prefix=f".{name}.", suffix=".candidate", dir=directory)
        candidate = Path(temp_name)
        try:
            with os.fdopen(fd, "w", encoding="utf-8", newline="\n") as file:
                json.dump(payload, file, ensure_ascii=False, separators=(",", ":"))
                file.write("\n")
                file.flush()
                os.fsync(file.fileno())
            with candidate.open("r", encoding="utf-8") as file:
                if json.load(file) != payload:
                    raise ValueError("candidate manifest read-back mismatch")
            return candidate
        except BaseException:
            candidate.unlink(missing_ok=True)
            raise

    def _atomic_write_bytes(self, name: str, payload: bytes) -> None:
        directory = self._settings.cache_dir
        fd, temp_name = tempfile.mkstemp(prefix=f".{name}.", suffix=".rollback", dir=directory)
        try:
            with os.fdopen(fd, "wb") as file:
                file.write(payload)
                file.flush()
                os.fsync(file.fileno())
            self._replace_file(temp_name, directory / name)
        finally:
            try:
                os.unlink(temp_name)
            except FileNotFoundError:
                pass

    @staticmethod
    def _replace_file(source: str | Path, destination: str | Path) -> None:
        """Use same-directory replacement, retrying transient Windows reader locks."""
        attempts = 20 if os.name == "nt" else 1
        for attempt in range(attempts):
            try:
                os.replace(source, destination)
                return
            except PermissionError:
                if attempt + 1 >= attempts:
                    raise
                time.sleep(0.01)

    @staticmethod
    def _manifest_bytes(manifest: dict[str, Any]) -> bytes:
        return (json.dumps(manifest, ensure_ascii=False, separators=(",", ":")) + "\n").encode("utf-8")

    @staticmethod
    def _verify_active_manifest(active_path: Path, manifest: dict[str, Any]) -> None:
        with active_path.open("r", encoding="utf-8") as file:
            if json.load(file) != manifest:
                raise ValueError("active manifest read-back mismatch")

    def _activate_manifest(self, manifest: dict[str, Any]) -> None:
        """Atomically publish a previously validated manifest, restoring the old one on failure."""
        directory = self._settings.cache_dir
        active_path = directory / "active.json"
        candidate_path = self._write_json_candidate("active.json", manifest)
        old_manifest = self._manifest
        old_bytes = (
            self._manifest_bytes(old_manifest) if old_manifest is not None
            else (active_path.read_bytes() if active_path.exists() else None)
        )
        try:
            if old_manifest is not None:
                old_corpus = directory / str(old_manifest.get("filename", ""))
                _validate_corpus_file(old_corpus, str(old_manifest.get("sha256", "")),
                                      int(old_manifest.get("record_count", -1)))
                self._atomic_write_bytes("previous.json", old_bytes or b"")
            self._replace_file(candidate_path, active_path)
            self._verify_active_manifest(active_path, manifest)
        except BaseException:
            try:
                if old_bytes is not None:
                    current_bytes = active_path.read_bytes() if active_path.exists() else None
                    if current_bytes != old_bytes:
                        self._atomic_write_bytes("active.json", old_bytes)
            except Exception as rollback_exc:
                logger.critical("knowledge cache manifest rollback failed category=%s", type(rollback_exc).__name__)
            raise
        finally:
            candidate_path.unlink(missing_ok=True)

    def _write_status(self, *, outcome: str, pages: int, records: int, rejected: int, failure: str | None, duration: float) -> None:
        status = {
            "last_attempt_at": datetime.now(timezone.utc).isoformat(),
            "outcome": outcome,
            "failure_category": failure,
            "pages": pages,
            "records": records,
            "rejected": rejected,
            "duration_seconds": round(duration, 3),
            "last_success_at": self._manifest.get("refreshed_at") if self._manifest else None,
        }
        self._write_json_atomic("status.json", status)

    def _prune_cache_generations(self, keep: set[str]) -> None:
        for path in self._settings.cache_dir.glob("corpus-*.jsonl"):
            if path.name not in keep:
                try:
                    path.unlink()
                except OSError as exc:
                    logger.warning("old knowledge cache could not be pruned category=%s", type(exc).__name__)

    def _refresh_sync(self) -> RefreshReport:
        with self._cache_path_lock:
            return self._refresh_locked_sync()

    def _refresh_locked_sync(self) -> RefreshReport:
        started = time.monotonic()
        cache_dir = self._settings.cache_dir
        stage = cache_dir / f".staging-{uuid.uuid4().hex}.jsonl"
        repository: CloudPageRepository | None = None
        reader: SupabaseCloudCorpusReader | None = None
        staged_retriever: LocalKnowledgeRetriever | None = None
        try:
            repository = self._repository_factory()
            reader = SupabaseCloudCorpusReader(repository, page_size=self._settings.page_size)
            records, cache_hash = self._write_staging_corpus(reader, stage)
            if records != reader.stats.records:
                raise ValueError("staging record count mismatch")
            # Reopen the closed staging file and validate bytes, complete schema,
            # identities, eligibility, metadata, content hashes, count and order.
            _validate_corpus_file(stage, cache_hash, records)
            final_name = f"corpus-{cache_hash}.jsonl"
            final_path = cache_dir / final_name
            if final_path.exists():
                _validate_corpus_file(final_path, cache_hash, records)
                stage.unlink(missing_ok=True)
            else:
                self._replace_file(stage, final_path)
            # Validate the actual final path after close/rename, then open and
            # exercise the exact LocalKnowledgeRetriever candidate before publish.
            _validate_corpus_file(final_path, cache_hash, records)
            staged_retriever = LocalKnowledgeRetriever(_iter_jsonl(final_path))
            if staged_retriever.document_count != records:
                raise ValueError("final FTS index count mismatch")
            indexed_term_hits = staged_retriever.probe_indexed_term()
            corpus_record_hits = _probe_retriever_against_corpus(staged_retriever, final_path)
            if indexed_term_hits < 1 or corpus_record_hits < 1:
                raise ValueError("final FTS5 index probe returned no results")
            fts_probe_hits = corpus_record_hits
            manifest = {
                "format_version": 1,
                "filename": final_name,
                "sha256": cache_hash,
                "record_count": records,
                "refreshed_at": datetime.now(timezone.utc).isoformat(),
                "eligibility": ["rights_status=approved", "review_status=approved", "publication_status=published"],
                "page_size": self._settings.page_size,
                "fts_probe_hits": fts_probe_hits,
            }
            keep_generations = {final_name}
            if self._manifest:
                previous_name = self._manifest.get("filename")
                if isinstance(previous_name, str):
                    keep_generations.add(previous_name)
            # Manifest activation is the final publication step. `_activate_manifest`
            # first preserves the verified old generation, then atomically replaces
            # active.json and restores the previous pointer if a caught interruption
            # or read-back failure occurs.
            self._activate_manifest(manifest)
            old_retriever = self._retriever
            self._retriever, self._manifest = staged_retriever, manifest
            staged_retriever = None
            if old_retriever is not None:
                old_retriever.close()
            self._prune_cache_generations(keep_generations)
            duration = time.monotonic() - started
            self._last_outcome, self._last_failure = "success", None
            self._last_refresh_pages, self._last_refresh_records = reader.stats.pages, records
            self._last_refresh_rejected = reader.stats.rejected
            try:
                self._write_status(outcome="success", pages=reader.stats.pages, records=records, rejected=reader.stats.rejected, failure=None, duration=duration)
            except Exception as exc:
                logger.warning("knowledge refresh succeeded but status persistence failed category=%s", type(exc).__name__)
            logger.info("knowledge refresh success pages=%d records=%d duration_seconds=%.3f cache_sha256=%s", reader.stats.pages, records, duration, cache_hash)
            return RefreshReport("success", records, reader.stats.pages, duration, cache_hash,
                                 rejected=reader.stats.rejected, fts_probe_hits=fts_probe_hits)
        except Exception as exc:
            duration = time.monotonic() - started
            failure = type(exc).__name__
            self._last_outcome, self._last_failure = "failed", failure
            pages = reader.stats.pages if reader is not None else 0
            retrieved = reader.stats.records if reader is not None else 0
            rejected = reader.stats.rejected if reader is not None else 0
            self._last_refresh_pages, self._last_refresh_records = pages, retrieved
            self._last_refresh_rejected = rejected
            try:
                self._write_status(outcome="failed", pages=pages, records=retrieved, rejected=rejected, failure=failure, duration=duration)
            except Exception:
                logger.error("knowledge refresh diagnostic state could not be persisted category=%s", type(exc).__name__)
            logger.error("knowledge refresh failed category=%s pages=%d records=%d rejected=%d duration_seconds=%.3f", failure, pages, retrieved, rejected, duration)
            return RefreshReport("failed", retrieved, pages, duration, None, failure, rejected)
        finally:
            if staged_retriever is not None:
                staged_retriever.close()
            stage.unlink(missing_ok=True)
            if repository is not None:
                repository.close()

    def _cache_age(self) -> float | None:
        if not self._manifest:
            return None
        try:
            refreshed = datetime.fromisoformat(self._manifest["refreshed_at"])
            if refreshed.tzinfo is None:
                return None
            return max(0.0, (datetime.now(timezone.utc) - refreshed.astimezone(timezone.utc)).total_seconds())
        except (KeyError, ValueError, TypeError):
            return None

    async def refresh(self) -> RefreshReport:
        """Force a refresh; on failure the active cache and index remain unchanged."""
        async with self._lock:
            await asyncio.to_thread(self._load_cache_sync)
            report = await self._refresh_in_thread()
            self._session_refresh_attempted = True
            return report

    async def _refresh_in_thread(self) -> RefreshReport:
        """Keep the provider lock until the actual worker thread has finished, even on cancellation."""
        worker = asyncio.create_task(asyncio.to_thread(self._refresh_sync))
        try:
            return await asyncio.shield(worker)
        except asyncio.CancelledError:
            # shield prevents cancellation from reaching the worker. Keep awaiting
            # it so the caller's surrounding async lock remains held and retrieve
            # any exceptional completion instead of abandoning an unobserved task.
            while not worker.done():
                try:
                    await asyncio.shield(worker)
                except asyncio.CancelledError:
                    continue
                except BaseException:
                    break
            try:
                worker.result()
            except BaseException as exc:
                logger.error("cancelled knowledge refresh worker ended category=%s", type(exc).__name__)
            raise

    async def diagnostics(self) -> CacheDiagnostics:
        async with self._lock:
            await asyncio.to_thread(self._load_cache_sync)
            manifest = self._manifest or {}
            return CacheDiagnostics(
                active=self._retriever is not None,
                cache_age_seconds=self._cache_age(),
                refreshed_at=manifest.get("refreshed_at"),
                record_count=int(manifest.get("record_count", 0)),
                cache_sha256=manifest.get("sha256"),
                last_outcome=self._last_outcome,
                failure_category=self._last_failure,
                pages=self._last_refresh_pages,
                records=self._last_refresh_records,
            )

    async def aclose(self) -> None:
        """Close the in-memory FTS index when the owning application shuts down."""
        async with self._lock:
            if self._retriever is not None:
                await asyncio.to_thread(self._retriever.close)
                self._retriever = None

    def _restore_previous_cache_sync(self) -> bool:
        with self._cache_path_lock:
            directory = self._settings.cache_dir
            previous_path = directory / "previous.json"
            retriever: LocalKnowledgeRetriever | None = None
            try:
                manifest = json.loads(previous_path.read_text(encoding="utf-8"))
                required_fields = {
                    "format_version", "filename", "sha256", "record_count", "refreshed_at",
                    "eligibility", "page_size", "fts_probe_hits",
                }
                if not isinstance(manifest, dict) or set(manifest) != required_fields:
                    return False
                version = manifest.get("format_version")
                filename = manifest.get("filename")
                cache_hash = manifest.get("sha256")
                count = manifest.get("record_count")
                page_size = manifest.get("page_size")
                probe_hits = manifest.get("fts_probe_hits")
                refreshed_at = manifest.get("refreshed_at")
                try:
                    timestamp = datetime.fromisoformat(refreshed_at)
                except (TypeError, ValueError):
                    return False
                if (not isinstance(version, int) or isinstance(version, bool) or version != 1
                        or not isinstance(filename, str) or Path(filename).name != filename
                        or not isinstance(cache_hash, str) or not re.fullmatch(r"[0-9a-f]{64}", cache_hash)
                        or filename != f"corpus-{cache_hash}.jsonl"
                        or not isinstance(count, int) or isinstance(count, bool) or count < 0
                        or timestamp.tzinfo is None or timestamp.utcoffset() is None
                        or manifest.get("eligibility") != [
                            "rights_status=approved", "review_status=approved", "publication_status=published"
                        ]
                        or not isinstance(page_size, int) or isinstance(page_size, bool)
                        or not 1 <= page_size <= _PAGE_MAX
                        or not isinstance(probe_hits, int) or isinstance(probe_hits, bool) or probe_hits < 1):
                    return False
                corpus_path = directory / filename
                _validate_corpus_file(corpus_path, cache_hash, count)
                retriever = LocalKnowledgeRetriever(_iter_jsonl(corpus_path))
                if (retriever.document_count != count or retriever.probe_indexed_term() < 1
                        or _probe_retriever_against_corpus(retriever, corpus_path) < 1):
                    return False
                self._atomic_write_bytes("active.json", self._manifest_bytes(manifest))
                self._verify_active_manifest(directory / "active.json", manifest)
                old_retriever = self._retriever
                self._retriever, self._manifest = retriever, manifest
                retriever = None
                if old_retriever is not None:
                    old_retriever.close()
                return True
            except Exception as exc:
                logger.error("previous knowledge cache restore failed category=%s", type(exc).__name__)
                return False
            finally:
                if retriever is not None:
                    retriever.close()

    async def restore_previous_cache(self) -> bool:
        """Validate and atomically restore the saved previous generation, if available."""
        async with self._lock:
            return await asyncio.to_thread(self._restore_previous_cache_sync)

    async def retrieve_many(
        self,
        queries: Iterable[RetrievalQuery],
        options: RetrievalOptions | None = None,
    ) -> tuple[RetrievalResult, ...]:
        """Search a fixed set of queries against one active cache generation."""
        query_list = tuple(queries)
        if not query_list:
            return ()
        selected = options or RetrievalOptions()
        original_queries = tuple(
            query.original_text
            if isinstance(query, (UnderstoodQuestion, QueryUnderstandingResult))
            else query
            for query in query_list
        )
        async with self._lock:
            await asyncio.to_thread(self._load_cache_sync)
            if not self._session_refresh_attempted:
                self._session_refresh_attempted = True
                # A verified persisted generation is already the session's
                # snapshot. Download the full corpus only when there is no
                # usable local generation; operators can force a read-only
                # refresh after publishing new library sources.
                if self._retriever is None:
                    report = await self._refresh_in_thread()
                    age = self._cache_age()
                else:
                    report = None
                    age = self._cache_age()
                if self._retriever is None:
                    status = RetrievalStatus.CACHE_ERROR if self._manifest is None else RetrievalStatus.UNAVAILABLE
                    return tuple(
                        RetrievalResult(
                            status, original, (), 0, age,
                            report.outcome if report is not None else self._last_outcome,
                            report.failure_category if report is not None else self._last_failure,
                        )
                        for original in original_queries
                    )
            age = self._cache_age()
            retriever = self._retriever
            if retriever is None:
                return tuple(
                    RetrievalResult(RetrievalStatus.UNAVAILABLE, original, (), 0, age,
                                    self._last_outcome, self._last_failure)
                    for original in original_queries
                )
            results: list[RetrievalResult] = []
            for query, original_query in zip(query_list, original_queries, strict=True):
                try:
                    search = (
                        retriever.search_understood
                        if isinstance(query, (UnderstoodQuestion, QueryUnderstandingResult))
                        else retriever.search
                    )
                    page = await asyncio.to_thread(
                        search,
                        query,
                        method=selected.method,
                        top_k=selected.top_k,
                        work_types=set(selected.work_types) if selected.work_types else None,
                        passage_types=set(selected.passage_types) if selected.passage_types else None,
                    )
                except Exception as exc:
                    results.append(RetrievalResult(
                        RetrievalStatus.UNAVAILABLE, original_query, (), 0, age,
                        self._last_outcome, type(exc).__name__,
                    ))
                    continue
                status = RetrievalStatus.SUCCESS if page.hits else RetrievalStatus.NO_RESULTS
                results.append(RetrievalResult(
                    status, original_query, page.hits, page.candidate_count, age,
                    self._last_outcome,
                    self._last_failure if self._last_outcome == "failed" else None,
                ))
            return tuple(results)

    async def retrieve(
        self,
        query: RetrievalQuery,
        options: RetrievalOptions | None = None,
    ) -> RetrievalResult:
        results = await self.retrieve_many((query,), options)
        if results:
            return results[0]
        return RetrievalResult(
            RetrievalStatus.UNAVAILABLE,
            query.original_text if isinstance(query, (UnderstoodQuestion, QueryUnderstandingResult)) else query,
            (), 0, None, "no_query_results", "no_query_results",
        )


def create_cloud_retrieval_provider(backend_root: Path) -> CloudKnowledgeRetrievalProvider:
    settings = CloudRetrievalSettings.from_environment(backend_root)

    def repository_factory() -> CloudPageRepository:
        return SupabaseKnowledgeRepository(
            supabase_url=settings.supabase_url,
            secret_key=settings.secret_key,
            timeout_seconds=settings.request_timeout_seconds,
        )

    return CloudKnowledgeRetrievalProvider(settings, repository_factory)
