from __future__ import annotations

import hashlib
import json
from dataclasses import dataclass
from typing import Any, Callable

import httpx

from app.knowledge.ingestion.tanzil_quran import DEFAULT_EXPECTED_COUNTS

BASE = "https://quranenc.com/api/v1"
ATTRIBUTION = "QuranEnc.com"
RIGHTS_NOTE = (
    "Oral permission reported from QuranEnc rights holders; no written license or document supplied. "
    "Follow published QuranEnc republication terms: preserve content unchanged, attribute QuranEnc.com, "
    "state version, retain source edition information, report corrections, and update to newer releases. "
    "The project owner has confirmed permission for project use. Rights, scientific review, and publication "
    "are separate decisions; this note does not change any edition status."
)


class QuranEncValidationError(ValueError):
    pass


@dataclass(frozen=True)
class TafsirPassage:
    passage_key: str
    text: str
    locator: dict[str, Any]
    content_sha256: str


@dataclass(frozen=True)
class TafsirSource:
    key: str
    version: str
    source_sha256: str
    raw_sha256: tuple[str, ...]
    source_metadata: dict[str, Any]
    passages: tuple[TafsirPassage, ...]


def _unwrap(payload: Any) -> Any:
    if isinstance(payload, dict) and "result" in payload:
        return payload["result"]
    return payload


def _hash(text: str) -> str:
    return hashlib.sha256(text.encode("utf-8")).hexdigest()


def _payload_array(payload: Any, context: str) -> list[dict[str, Any]]:
    payload = _unwrap(payload)
    if isinstance(payload, dict):
        for key in ("result", "data", "translations", "tafsirs"):
            if isinstance(payload.get(key), list):
                payload = payload[key]
                break
    if not isinstance(payload, list) or any(not isinstance(row, dict) for row in payload):
        raise QuranEncValidationError(f"QuranEnc returned an invalid {context} shape.")
    return payload


class QuranEncClient:
    def __init__(self, client: Any | None = None):
        self.client = client or httpx.Client(timeout=45)
        self._raw_hashes: list[str] = []

    def close(self) -> None:
        self.client.close()

    def get(self, path: str) -> Any:
        response = self.client.get(f"{BASE}/{path.lstrip('/')}")
        if response.is_error:
            raise QuranEncValidationError(f"QuranEnc returned HTTP {response.status_code} for API request.")
        raw = response.content
        self._raw_hashes.append(hashlib.sha256(raw).hexdigest())
        try:
            return response.json()
        except ValueError:
            raise QuranEncValidationError("QuranEnc returned invalid JSON.") from None


def _edition_entry(rows: list[dict[str, Any]], key: str) -> dict[str, Any]:
    match = [row for row in rows if row.get("key") == key]
    if len(match) != 1:
        raise QuranEncValidationError(f"Expected one QuranEnc catalog entry for {key}; found {len(match)}.")
    return match[0]


def _version(metadata: dict[str, Any], expected: str, key: str) -> str:
    actual = str(metadata.get("version", "")).removeprefix("V")
    if actual != expected.removeprefix("V"):
        raise QuranEncValidationError(f"Expected {key} {expected}; QuranEnc reports {actual or 'no version'}.")
    return expected


def load_moyassar(client: QuranEncClient) -> TafsirSource:
    edition = _unwrap(client.get("translations/updates?key=arabic_moyassar"))
    if not isinstance(edition, dict) or edition.get("key") != "arabic_moyassar":
        raise QuranEncValidationError("QuranEnc returned an invalid arabic_moyassar version record.")
    version = _version(edition, "V1.0.1", "arabic_moyassar")
    passages: list[TafsirPassage] = []
    for surah, max_ayah in DEFAULT_EXPECTED_COUNTS.items():
        rows = _payload_array(client.get(f"translation/sura/arabic_moyassar/{surah}"), f"surah {surah}")
        if len(rows) != max_ayah:
            raise QuranEncValidationError(f"Surah {surah} has {len(rows)} rows; expected {max_ayah}.")
        for row in rows:
            try:
                s, a = int(row["sura"]), int(row["aya"])
                text = row["translation"]
            except (KeyError, TypeError, ValueError):
                raise QuranEncValidationError(f"Invalid ayah record in surah {surah}.") from None
            if s != surah or not isinstance(text, str) or not text.strip():
                raise QuranEncValidationError(f"Invalid or empty explanation at {surah}:{row.get('aya')}.")
            passages.append(TafsirPassage(f"{s}:{a}", text, {"surah_number": s, "from_aya": a, "to_aya": a,
                "quranenc_id": row.get("id"), "quranenc_record": dict(row), "source_key": "arabic_moyassar",
                "source_version": version, "attribution": ATTRIBUTION}, _hash(text)))
    expected = {(s, a) for s, n in DEFAULT_EXPECTED_COUNTS.items() for a in range(1, n + 1)}
    coords = [(p.locator["surah_number"], p.locator["from_aya"]) for p in passages]
    if len(passages) != 6236 or len(set(coords)) != 6236 or set(coords) != expected:
        raise QuranEncValidationError("Moyassar must contain exactly one passage for each of 6,236 ayahs.")
    return _source("arabic_moyassar", version, client, passages, source_metadata=edition)


def load_saadi(client: QuranEncClient) -> TafsirSource:
    catalog = _payload_array(client.get("tafsirs/list/ar?localization=ar"), "tafsir catalog")
    edition = _edition_entry(catalog, "arabic_saadi")
    version = _version(edition, "V1.0.0", "arabic_saadi")
    passages: list[TafsirPassage] = []
    id_counts: dict[str, int] = {}
    covered: dict[int, set[int]] = {s: set() for s in DEFAULT_EXPECTED_COUNTS}
    raw_blocks: list[dict[str, Any]] = []
    for surah in DEFAULT_EXPECTED_COUNTS:
        blocks = _payload_array(client.get(f"tafsir/sura/arabic_saadi/{surah}"), f"surah {surah}")
        for block in blocks:
            required = ("id", "sura", "from_aya", "to_aya", "type", "text")
            if any(key not in block for key in required):
                raise QuranEncValidationError(f"Saadi block in surah {surah} is missing required fields.")
            raw_id = block["id"]
            if raw_id is None or isinstance(raw_id, bool) or (isinstance(raw_id, str) and not raw_id.strip()):
                raise QuranEncValidationError(f"Saadi block in surah {surah} has no usable original id.")
            if not isinstance(block["type"], str) or not block["type"].strip():
                raise QuranEncValidationError(f"Saadi block in surah {surah} has no usable original type.")
            try:
                block_id = str(raw_id)
                s, first, last = int(block["sura"]), int(block["from_aya"]), int(block["to_aya"])
            except (TypeError, ValueError):
                raise QuranEncValidationError(f"Saadi block has invalid coordinates in surah {surah}.") from None
            content = block["text"]
            if s != surah or not isinstance(content, str) or not content.strip():
                raise QuranEncValidationError(f"Saadi block {block.get('id')} is empty or assigned to wrong surah.")
            if first == 0 and last == 0:
                pass
            elif not 1 <= first <= last <= DEFAULT_EXPECTED_COUNTS[s]:
                raise QuranEncValidationError(f"Saadi block {block_id} has invalid range {s}:{first}-{last}.")
            else:
                covered[s].update(range(first, last + 1))
            # All original API fields are retained verbatim in locator; text remains byte-for-byte in original_text.
            locator = {"quranenc_block": dict(block), "quranenc_id": block["id"], "surah_number": s,
                       "from_aya": first, "to_aya": last, "type": block["type"],
                       "source_key": "arabic_saadi", "source_version": version, "attribution": ATTRIBUTION}
            # An ordinal suffix preserves repeated IDs and duplicate blocks under the schema's unique passage key.
            ordinal = id_counts.get(block_id, 0)
            passage_key = f"quranenc:{block_id}:{ordinal}"
            passages.append(TafsirPassage(passage_key, content, locator, _hash(content)))
            id_counts[block_id] = ordinal + 1
            raw_blocks.append(block)
    missing = [(s, a) for s, n in DEFAULT_EXPECTED_COUNTS.items() for a in range(1, n + 1) if a not in covered[s]]
    if missing:
        raise QuranEncValidationError(f"Saadi coverage has gaps; first missing coordinate {missing[0][0]}:{missing[0][1]}.")
    return _source("arabic_saadi", version, client, passages, raw_blocks=raw_blocks, source_metadata=edition)


def _source(key: str, version: str, client: QuranEncClient, passages: list[TafsirPassage],
            raw_blocks: list[dict[str, Any]] | None = None,
            source_metadata: dict[str, Any] | None = None) -> TafsirSource:
    canonical = json.dumps(raw_blocks if raw_blocks is not None else [
                               {"locator": p.locator, "text": p.text} for p in passages],
                           ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    return TafsirSource(key, version, hashlib.sha256(canonical).hexdigest(), tuple(client._raw_hashes),
                        source_metadata or {}, tuple(passages))


def load_source(loader: Callable[[QuranEncClient], TafsirSource]) -> TafsirSource:
    client = QuranEncClient()
    try:
        return loader(client)
    finally:
        client.close()
