from __future__ import annotations

import hashlib
from collections import Counter, defaultdict
from dataclasses import dataclass
from typing import Any, Protocol

from app.knowledge.ingestion.tanzil_quran import DEFAULT_EXPECTED_COUNTS, ParsedQuran

DEFAULT_EDITION_KEY = "tanzil-uthmani-v1.1-hafs"
PAGE_SIZE = 1000

REQUIRED_COLUMNS = {
    "source_editions": {"id", "edition_key"},
    "source_passages": {
        "id", "source_edition_id", "passage_key", "passage_type",
        "original_text", "locator", "content_sha256",
    },
    "quran_passage_metadata": {
        "passage_id", "source_edition_id", "passage_type",
        "surah_number", "ayah_number",
    },
}


class ReadOnlyVerificationError(RuntimeError):
    """Sanitized error raised when a read-only verification cannot complete."""


class ReadOnlyRestClient(Protocol):
    def get_json(self, resource: str, *, params: dict[str, str] | None = None) -> Any: ...


@dataclass(frozen=True)
class VerificationReport:
    source_sha256: str
    expected_ayahs: int
    stored_passages: int
    stored_metadata: int
    matched: int
    missing: tuple[str, ...]
    duplicates: tuple[str, ...]
    unexpected: tuple[str, ...]
    invalid: tuple[str, ...]
    text_mismatches: tuple[dict[str, str], ...]

    @property
    def passed(self) -> bool:
        return not (
            self.missing or self.duplicates or self.unexpected
            or self.invalid or self.text_mismatches
        ) and self.matched == self.expected_ayahs

    def as_dict(self) -> dict[str, Any]:
        return {
            "result": "passed" if self.passed else "mismatch",
            "source_sha256": self.source_sha256,
            "expected_ayahs": self.expected_ayahs,
            "stored_passages": self.stored_passages,
            "stored_metadata": self.stored_metadata,
            "matched": self.matched,
            "missing_count": len(self.missing),
            "missing": list(self.missing),
            "duplicate_count": len(self.duplicates),
            "duplicates": list(self.duplicates),
            "unexpected_count": len(self.unexpected),
            "unexpected": list(self.unexpected),
            "invalid_count": len(self.invalid),
            "invalid": list(self.invalid),
            "text_mismatch_count": len(self.text_mismatches),
            # Only coordinates and hashes are reported. Verse text is never emitted.
            "text_mismatches": list(self.text_mismatches),
        }


def _rows(value: Any, resource: str) -> list[dict[str, Any]]:
    if not isinstance(value, list) or any(not isinstance(row, dict) for row in value):
        raise ReadOnlyVerificationError(
            f"Supabase returned an unexpected data shape for knowledge.{resource}."
        )
    return value


def _paged_rows(
    client: ReadOnlyRestClient,
    resource: str,
    *,
    select: str,
    filters: dict[str, str],
    page_size: int = PAGE_SIZE,
) -> list[dict[str, Any]]:
    result: list[dict[str, Any]] = []
    offset = 0
    while True:
        params = {"select": select, **filters, "limit": str(page_size), "offset": str(offset)}
        page = _rows(client.get_json(resource, params=params), resource)
        result.extend(page)
        if len(page) < page_size:
            return result
        offset += page_size


def verify_tanzil_rows(
    source: ParsedQuran,
    *,
    schema: dict[str, set[str]],
    client: ReadOnlyRestClient,
    edition_key: str = DEFAULT_EDITION_KEY,
    page_size: int = PAGE_SIZE,
) -> VerificationReport:
    """Compare original source verses to the cloud rows using GET-only access."""
    missing_schema = {
        table: sorted(columns - schema.get(table, set()))
        for table, columns in REQUIRED_COLUMNS.items()
        if columns - schema.get(table, set())
    }
    if missing_schema:
        names = "; ".join(f"{table}: {','.join(cols)}" for table, cols in missing_schema.items())
        raise ReadOnlyVerificationError(f"Required columns were not found in the exposed schema ({names}).")

    editions = _rows(
        client.get_json("source_editions", params={
            "select": "id,edition_key", "edition_key": f"eq.{edition_key}",
        }),
        "source_editions",
    )
    if len(editions) != 1:
        raise ReadOnlyVerificationError(
            f"Expected exactly one source edition for key {edition_key}; found {len(editions)}."
        )
    edition_id = str(editions[0].get("id", ""))
    if not edition_id:
        raise ReadOnlyVerificationError("The matching source edition has no identifier.")

    metadata = _paged_rows(
        client, "quran_passage_metadata",
        select="passage_id,source_edition_id,passage_type,surah_number,ayah_number",
        filters={"source_edition_id": f"eq.{edition_id}"}, page_size=page_size,
    )
    passages = _paged_rows(
        client, "source_passages",
        select="id,source_edition_id,passage_key,passage_type,original_text,locator,content_sha256",
        filters={"source_edition_id": f"eq.{edition_id}"}, page_size=page_size,
    )

    expected_by_coord = {(verse.surah_number, verse.ayah_number): verse for verse in source.verses}
    metadata_by_coord: dict[tuple[int, int], list[dict[str, Any]]] = defaultdict(list)
    invalid: list[str] = []
    for row in metadata:
        try:
            coord = (int(row["surah_number"]), int(row["ayah_number"]))
        except (KeyError, TypeError, ValueError):
            invalid.append("metadata row has invalid surah_number/ayah_number")
            continue
        metadata_by_coord[coord].append(row)
        maximum_ayah = DEFAULT_EXPECTED_COUNTS.get(coord[0])
        if maximum_ayah is None or not 1 <= coord[1] <= maximum_ayah:
            invalid.append(f"metadata has out-of-range coordinate {coord[0]}:{coord[1]}")
        if row.get("source_edition_id") != edition_id:
            invalid.append(f"metadata {coord[0]}:{coord[1]} belongs to another edition")
        if row.get("passage_type") != "quran":
            invalid.append(f"metadata {coord[0]}:{coord[1]} has passage_type other than quran")

    passages_by_id: dict[str, list[dict[str, Any]]] = defaultdict(list)
    passages_by_key: dict[str, list[dict[str, Any]]] = defaultdict(list)
    for row in passages:
        row_id = str(row.get("id", ""))
        if row_id:
            passages_by_id[row_id].append(row)
        key = str(row.get("passage_key", ""))
        passages_by_key[key].append(row)
        if row.get("source_edition_id") != edition_id:
            invalid.append(f"passage {key or '[empty key]'} belongs to another edition")
        if row.get("passage_type") != "quran":
            invalid.append(f"passage {key or '[empty key]'} has passage_type other than quran")

    duplicates: list[str] = []
    for coord, rows in metadata_by_coord.items():
        if len(rows) > 1:
            duplicates.append(f"metadata {coord[0]}:{coord[1]} ({len(rows)} rows)")
    for key, rows in passages_by_key.items():
        if len(rows) > 1:
            duplicates.append(f"passage_key {key or '[empty]'} ({len(rows)} rows)")

    missing: list[str] = []
    unexpected: list[str] = []
    text_mismatches: list[dict[str, str]] = []
    matched = 0

    for coord, rows in metadata_by_coord.items():
        if coord not in expected_by_coord:
            unexpected.append(f"metadata {coord[0]}:{coord[1]}")
    for key in passages_by_key:
        parts = key.split(":", 1)
        try:
            coord = (int(parts[0]), int(parts[1])) if len(parts) == 2 else None
        except ValueError:
            coord = None
        if coord is None:
            invalid.append(f"passage has invalid passage_key {key or '[empty]'}")
        elif coord[0] not in DEFAULT_EXPECTED_COUNTS or not 1 <= coord[1] <= DEFAULT_EXPECTED_COUNTS[coord[0]]:
            invalid.append(f"passage_key has out-of-range coordinate {coord[0]}:{coord[1]}")
        elif coord not in expected_by_coord:
            unexpected.append(f"passage {coord[0]}:{coord[1]}")

    for coord, expected in expected_by_coord.items():
        label = f"{coord[0]}:{coord[1]}"
        meta_rows = metadata_by_coord.get(coord, [])
        if not meta_rows:
            missing.append(f"metadata {label}")
            continue
        if len(meta_rows) != 1:
            continue
        meta = meta_rows[0]
        passage_id = str(meta.get("passage_id", ""))
        linked_rows = passages_by_id.get(passage_id, [])
        if not linked_rows:
            missing.append(f"passage linked by metadata {label}")
            continue
        if len(linked_rows) != 1:
            invalid.append(f"metadata {label} links to a non-unique passage id")
            continue
        passage = linked_rows[0]
        expected_key = expected.passage_key
        if passage.get("passage_key") != expected_key:
            invalid.append(f"metadata {label} links to passage_key {passage.get('passage_key', '')}")
        locator = passage.get("locator")
        if not isinstance(locator, dict) or locator.get("surah_number") != coord[0] or locator.get("ayah_number") != coord[1]:
            invalid.append(f"passage {label} locator does not match metadata")
        stored_text = passage.get("original_text")
        if not isinstance(stored_text, str):
            invalid.append(f"passage {label} has no string original_text")
            continue
        expected_hash = hashlib.sha256(expected.text.encode("utf-8")).hexdigest()
        stored_hash = hashlib.sha256(stored_text.encode("utf-8")).hexdigest()
        if stored_text != expected.text:
            text_mismatches.append({
                "coordinate": label,
                "expected_sha256": expected_hash,
                "stored_sha256": stored_hash,
            })
            continue
        db_hash = passage.get("content_sha256")
        if db_hash is not None and str(db_hash).lower() != expected_hash:
            invalid.append(f"passage {label} content_sha256 does not match original_text")
            continue
        matched += 1

    # Check that every stored passage is referenced by precisely one metadata row.
    linked_counts = Counter(str(row.get("passage_id", "")) for row in metadata)
    for passage in passages:
        pid = str(passage.get("id", ""))
        if pid and linked_counts[pid] == 0:
            unexpected.append(f"unreferenced passage {passage.get('passage_key', '[empty key]')}")
        elif pid and linked_counts[pid] > 1:
            duplicates.append(f"passage id {passage.get('passage_key', '[empty key]')} referenced {linked_counts[pid]} times")

    return VerificationReport(
        source_sha256=source.source_sha256,
        expected_ayahs=len(source.verses),
        stored_passages=len(passages),
        stored_metadata=len(metadata),
        matched=matched,
        missing=tuple(sorted(set(missing))),
        duplicates=tuple(sorted(set(duplicates))),
        unexpected=tuple(sorted(set(unexpected))),
        invalid=tuple(sorted(set(invalid))),
        text_mismatches=tuple(sorted(text_mismatches, key=lambda item: item["coordinate"])),
    )


class SupabaseReadOnlyRestClient:
    """Minimal REST client whose only exposed HTTP operation is GET."""

    def __init__(self, *, supabase_url: str, secret_key: str, http_client: Any | None = None):
        import httpx

        if not supabase_url.strip():
            raise ReadOnlyVerificationError("SUPABASE_URL is required.")
        if not secret_key.strip():
            raise ReadOnlyVerificationError("SUPABASE_SECRET_KEY is required.")
        self._base_url = supabase_url.rstrip("/") + "/rest/v1"
        self._client = http_client or httpx.Client(timeout=30.0)
        self._headers = {
            "apikey": secret_key,
            "Accept-Profile": "knowledge",
        }

    def close(self) -> None:
        self._client.close()

    def get_json(self, resource: str, *, params: dict[str, str] | None = None) -> Any:
        import httpx

        if resource == "":
            url = self._base_url + "/"
        else:
            url = f"{self._base_url}/{resource}"
        try:
            response = self._client.get(url, params=params, headers=self._headers)
        except httpx.HTTPError as exc:
            raise ReadOnlyVerificationError(
                f"Supabase GET failed ({type(exc).__name__}); request details suppressed."
            ) from None
        if response.is_error:
            raise ReadOnlyVerificationError(
                f"Supabase returned HTTP {response.status_code} for read-only knowledge verification."
            )
        try:
            return response.json()
        except ValueError:
            raise ReadOnlyVerificationError("Supabase returned a non-JSON response.") from None


def introspect_knowledge_schema(client: ReadOnlyRestClient) -> dict[str, set[str]]:
    """Read exposed OpenAPI definitions and return actual columns for used tables."""
    document = client.get_json("")
    if not isinstance(document, dict) or not isinstance(document.get("definitions"), dict):
        raise ReadOnlyVerificationError("Could not read the exposed knowledge schema definition.")
    result: dict[str, set[str]] = {}
    for table in REQUIRED_COLUMNS:
        definition = document["definitions"].get(table)
        properties = definition.get("properties") if isinstance(definition, dict) else None
        if not isinstance(properties, dict):
            raise ReadOnlyVerificationError(f"Table knowledge.{table} is absent from the exposed schema.")
        result[table] = set(properties)
    return result
