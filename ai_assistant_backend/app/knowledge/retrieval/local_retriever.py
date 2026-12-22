from __future__ import annotations

import json
import math
import sqlite3
import threading
from functools import wraps
from dataclasses import dataclass
from enum import StrEnum
from typing import Any, Iterable

from app.knowledge.query_understanding import QueryUnderstandingResult, UnderstoodQuestion

from .arabic_text import locator_search_text, normalize_search_text, search_terms, tokenize


class RetrievalMethod(StrEnum):
    BM25 = "bm25"
    LEXICAL_COVERAGE = "lexical_coverage"


@dataclass(frozen=True)
class SearchHit:
    passage_id: str
    passage_key: str
    passage_type: str
    original_text: str
    locator: dict[str, Any]
    source_work: dict[str, Any]
    source_edition: dict[str, Any]
    quran_metadata: dict[str, Any] | None
    quran_surah: dict[str, Any] | None
    hadith_metadata: dict[str, Any] | None
    hadith_assessments: tuple[dict[str, Any], ...]
    taxonomies: tuple[dict[str, Any], ...]
    content_sha256: str | None
    score: float
    method: str
    matched_query_terms: tuple[str, ...]

    @classmethod
    def from_payload(cls, payload: dict[str, Any], score: float, method: RetrievalMethod | str,
                     matched_query_terms: Iterable[str]) -> "SearchHit":
        passage = payload["passage"]
        edition = payload["edition"]
        work = payload["work"]
        return cls(
            passage_id=passage["id"],
            passage_key=passage["passage_key"],
            passage_type=passage["passage_type"],
            original_text=passage["original_text"],
            locator=passage.get("locator") or {},
            source_work={key: work.get(key) for key in ("id", "title", "original_title", "author_display", "work_type")},
            source_edition={key: edition.get(key) for key in (
                "id", "edition_key", "edition_title", "publisher", "editor_or_verifier",
                "publication_year", "source_uri", "license_name", "license_uri",
                "rights_status", "review_status", "publication_status",
            )},
            quran_metadata=payload.get("quran_metadata"),
            quran_surah=payload.get("quran_surah"),
            hadith_metadata=payload.get("hadith_metadata"),
            hadith_assessments=tuple(payload.get("hadith_assessments") or ()),
            taxonomies=tuple(
                taxonomy
                for link in (payload.get("taxonomies") or ())
                if isinstance(link, dict)
                for taxonomy in [link.get("taxonomy", link)]
                if isinstance(taxonomy, dict)
            ),
            content_sha256=passage.get("content_sha256"),
            score=score,
            method=method.value if isinstance(method, RetrievalMethod) else method,
            matched_query_terms=tuple(matched_query_terms),
        )


@dataclass(frozen=True)
class SearchPage:
    query: str
    normalized_query: str
    method: str
    candidate_count: int
    hits: tuple[SearchHit, ...]


def _serialized_db_access(method):
    @wraps(method)
    def wrapped(self, *args, **kwargs):
        with self._db_lock:
            return method(self, *args, **kwargs)
    return wrapped


class LocalKnowledgeRetriever:
    """In-memory SQLite FTS5 index over a local approved-edition snapshot.

    The raw `original_text` remains in each payload. Only derived strings are indexed.
    The instance has no Supabase or network dependency.
    """

    def __init__(self, records: Iterable[dict[str, Any]]):
        self._db_lock = threading.RLock()
        self._db = sqlite3.connect(":memory:", check_same_thread=False)
        self._db.row_factory = sqlite3.Row
        self._db.execute("PRAGMA temp_store=MEMORY")
        self._db.execute(
            "CREATE TABLE retrieval_docs (passage_id TEXT PRIMARY KEY, work_type TEXT NOT NULL, "
            "passage_type TEXT NOT NULL, payload TEXT NOT NULL, body_surface TEXT NOT NULL, "
            "locator_surface TEXT NOT NULL, source_surface TEXT NOT NULL)"
        )
        self._db.execute(
            "CREATE VIRTUAL TABLE retrieval_fts USING fts5(passage_id UNINDEXED, body, locator, source_meta, tokenize='unicode61')"
        )
        count = 0
        seen: set[str] = set()
        docs_batch: list[tuple[str, str, str, str, str, str, str]] = []
        fts_batch: list[tuple[str, str, str, str]] = []
        for record in records:
            passage = record["passage"]
            edition = record["edition"]
            if (edition.get("rights_status"), edition.get("review_status"), edition.get("publication_status")) != (
                "approved", "approved", "published"
            ):
                raise ValueError(f"Ineligible edition in local Retrieval corpus: {edition.get('id')}")
            passage_id = passage["id"]
            if passage_id in seen:
                raise ValueError(f"Duplicate passage ID in local Retrieval corpus: {passage_id}")
            seen.add(passage_id)
            work = record["work"]
            locator_text = locator_search_text(passage.get("locator") or {})
            quran_meta = record.get("quran_metadata") or {}
            surah = record.get("quran_surah") or {}
            hadith_meta = record.get("hadith_metadata") or {}
            structured_terms = " ".join(str(value) for value in (
                quran_meta.get("surah_number"), quran_meta.get("ayah_number"),
                surah.get("name_arabic"), surah.get("name_transliteration"),
                hadith_meta.get("hadith_number"), hadith_meta.get("numbering_scheme"),
                hadith_meta.get("book_reference"), hadith_meta.get("chapter_reference"),
                hadith_meta.get("narrator_text"),
            ) if value is not None)
            source_meta = " ".join(str(value) for value in (
                work.get("title"), work.get("original_title"), work.get("author_display"),
                work.get("work_type"), edition.get("edition_title"), edition.get("edition_key"),
                structured_terms,
            ) if value)
            body = " ".join(search_terms(passage.get("original_text") or ""))
            locator = " ".join(search_terms(locator_text + " " + structured_terms))
            source = " ".join(search_terms(source_meta))
            body_surface = " ".join(tokenize(passage.get("original_text") or ""))
            locator_surface = " ".join(tokenize(locator_text + " " + structured_terms))
            source_surface = " ".join(tokenize(source_meta))
            payload = json.dumps(record, ensure_ascii=False, separators=(",", ":"))
            docs_batch.append((passage_id, work["work_type"], passage["passage_type"], payload,
                               body_surface, locator_surface, source_surface))
            fts_batch.append((passage_id, body, locator, source))
            count += 1
            if len(docs_batch) >= 500:
                self._db.executemany("INSERT INTO retrieval_docs VALUES (?, ?, ?, ?, ?, ?, ?)", docs_batch)
                self._db.executemany("INSERT INTO retrieval_fts VALUES (?, ?, ?, ?)", fts_batch)
                docs_batch.clear()
                fts_batch.clear()
        if docs_batch:
            self._db.executemany("INSERT INTO retrieval_docs VALUES (?, ?, ?, ?, ?, ?, ?)", docs_batch)
            self._db.executemany("INSERT INTO retrieval_fts VALUES (?, ?, ?, ?)", fts_batch)
        self._db.commit()
        self.document_count = count
        self.passage_ids = frozenset(seen)
        self._ablation_cache: tuple[str, list[str], list[sqlite3.Row], dict[str, set[str]], dict[str, int]] | None = None

    @_serialized_db_access
    def close(self) -> None:
        self._db.close()

    def _filter_sql(self, *, work_types: set[str] | None, passage_types: set[str] | None) -> tuple[str, list[str]]:
        clauses: list[str] = []
        values: list[str] = []
        for column, items in (("work_type", work_types), ("passage_type", passage_types)):
            if items:
                placeholders = ",".join("?" for _ in items)
                clauses.append(f"d.{column} IN ({placeholders})")
                values.extend(sorted(items))
        return (" AND " + " AND ".join(clauses) if clauses else ""), values

    @staticmethod
    def _fts_expression(terms: list[str]) -> str:
        return " OR ".join(f'"{term}"' for term in terms)

    @_serialized_db_access
    def candidate_matches(self, query: str, passage_ids: Iterable[str]) -> set[str]:
        """Return gold passage IDs in the untruncated lexical candidate set."""
        ids = list(dict.fromkeys(passage_ids))
        terms = search_terms(query, query=True)
        if not ids or not terms:
            return set()
        expr = self._fts_expression(terms)
        rows = self._db.execute(
            "SELECT f.passage_id FROM retrieval_fts f "
            "WHERE retrieval_fts MATCH ? AND f.passage_id IN (" + ",".join("?" for _ in ids) + ")",
            [expr, *ids],
        ).fetchall()
        return {row["passage_id"] for row in rows}

    @_serialized_db_access
    def search(self, query: str, *, method: RetrievalMethod | str = RetrievalMethod.BM25,
               top_k: int = 10, work_types: set[str] | None = None,
               passage_types: set[str] | None = None) -> SearchPage:
        if top_k < 1:
            raise ValueError("top_k must be at least 1")
        selected_method = RetrievalMethod(method)
        terms = search_terms(query, query=True)
        normalized_query = normalize_search_text(query)
        if not terms:
            return SearchPage(query, normalized_query, selected_method.value, 0, ())
        expr = self._fts_expression(terms)
        filter_sql, filter_values = self._filter_sql(work_types=work_types, passage_types=passage_types)
        count_sql = (
            "SELECT COUNT(*) FROM retrieval_fts f JOIN retrieval_docs d ON d.passage_id=f.passage_id "
            "WHERE retrieval_fts MATCH ?" + filter_sql
        )
        candidate_count = int(self._db.execute(count_sql, [expr, *filter_values]).fetchone()[0])
        if candidate_count == 0:
            return SearchPage(query, normalized_query, selected_method.value, 0, ())

        matched_by_doc: dict[str, set[str]] = {}
        document_frequency: dict[str, int] = {}
        for term in terms:
            term_expr = self._fts_expression([term])
            rows = self._db.execute(
                "SELECT f.passage_id FROM retrieval_fts f JOIN retrieval_docs d ON d.passage_id=f.passage_id "
                "WHERE retrieval_fts MATCH ?" + filter_sql,
                [term_expr, *filter_values],
            ).fetchall()
            document_frequency[term] = len(rows)
            for row in rows:
                matched_by_doc.setdefault(row["passage_id"], set()).add(term)

        if selected_method is RetrievalMethod.BM25:
            rows = self._db.execute(
                "SELECT d.passage_id,d.payload,bm25(retrieval_fts,0.0,1.0,2.0,0.2) AS rank "
                "FROM retrieval_fts JOIN retrieval_docs d ON d.passage_id=retrieval_fts.passage_id "
                "WHERE retrieval_fts MATCH ?" + filter_sql + " ORDER BY rank ASC,d.passage_id ASC LIMIT ?",
                [expr, *filter_values, top_k],
            ).fetchall()
            scored = [(row["passage_id"], json.loads(row["payload"]), -float(row["rank"])) for row in rows]
        else:
            scored_candidates: list[tuple[float, str]] = []
            for passage_id, matched in matched_by_doc.items():
                coverage = len(matched) / len(terms)
                idf_sum = sum(math.log(1.0 + (self.document_count - document_frequency[t] + 0.5) /
                                       (document_frequency[t] + 0.5)) for t in matched)
                score = coverage * 1000.0 + idf_sum
                scored_candidates.append((score, passage_id))
            scored_candidates.sort(key=lambda item: (-item[0], item[1]))
            chosen = scored_candidates[:top_k]
            payload_rows = self._db.execute(
                "SELECT passage_id,payload FROM retrieval_docs WHERE passage_id IN (" +
                ",".join("?" for _ in chosen) + ")", [pid for _, pid in chosen]
            ).fetchall() if chosen else []
            payload_map = {row["passage_id"]: json.loads(row["payload"]) for row in payload_rows}
            score_map = {pid: score for score, pid in chosen}
            scored = [(pid, payload_map[pid], score_map[pid]) for _, pid in chosen]

        hits = tuple(
            SearchHit.from_payload(payload, score, selected_method,
                                   sorted(matched_by_doc.get(passage_id, set())))
            for passage_id, payload, score in scored
        )
        return SearchPage(query, normalized_query, selected_method.value, candidate_count, hits)

    @_serialized_db_access
    def probe_indexed_term(self) -> int:
        """Query FTS5 using a term read from its own indexed body, without returning the term."""
        rows = self._db.execute(
            "SELECT body FROM retrieval_fts WHERE body <> '' ORDER BY passage_id"
        ).fetchall()
        for row in rows:
            for term in str(row["body"]).split():
                page = self.search(term, method=RetrievalMethod.BM25, top_k=1)
                if page.hits:
                    return len(page.hits)
        return 0

    def search_understood(
        self,
        question: UnderstoodQuestion | QueryUnderstandingResult,
        *,
        method: RetrievalMethod | str = RetrievalMethod.BM25,
        top_k: int = 10,
        work_types: set[str] | None = None,
        passage_types: set[str] | None = None,
    ) -> SearchPage:
        """Use a prepared lexical form while retaining the user's raw wording.

        Candidate generation and ranking remain those of `search`; this adapter
        only makes the understanding boundary explicit for one query. Multi-query
        orchestration and merge happen in the application layer.
        """
        page = self.search(
            question.search_text,
            method=method,
            top_k=top_k,
            work_types=work_types,
            passage_types=passage_types,
        )
        return SearchPage(
            query=question.original_text,
            normalized_query=page.normalized_query,
            method=page.method,
            candidate_count=page.candidate_count,
            hits=page.hits,
        )

    @_serialized_db_access
    def rank_ablation(self, query: str, *, variant: str, top_k: int = 10) -> SearchPage:
        """Rank the unchanged lexical candidate pool with an experimental scorer.

        Variants are deliberately local and deterministic. They only read derived
        index fields; payload text and source records are never rewritten.
        """
        if top_k < 1:
            raise ValueError("top_k must be at least 1")
        allowed = {
            "bm25_base", "bm25_body_heavy", "bm25_locator_heavy", "bm25_meta_heavy",
            "coverage_common_suppressed", "phrase_boost", "hybrid_rrf",
            "hybrid_rrf_phrase", "hybrid_rrf_topic", "combined",
        }
        if variant not in allowed:
            raise ValueError(f"Unknown ranking ablation: {variant}")
        terms = search_terms(query, query=True)
        normalized_query = normalize_search_text(query)
        if not terms:
            return SearchPage(query, normalized_query, variant, 0, ())
        expr = self._fts_expression(terms)
        key = normalize_search_text(query)
        cached = self._ablation_cache
        if cached is not None and cached[0] == key and cached[1] == terms:
            _, _, rows, matched, dfs = cached
        else:
            rows = self._db.execute(
                "SELECT d.passage_id,d.work_type,d.body_surface,d.locator_surface,d.source_surface,"
                "-bm25(retrieval_fts,0.0,1.0,2.0,0.2) AS bm25_base,"
                "-bm25(retrieval_fts,0.0,2.2,1.0,0.15) AS bm25_body_heavy,"
                "-bm25(retrieval_fts,0.0,0.8,3.0,0.15) AS bm25_locator_heavy,"
                "-bm25(retrieval_fts,0.0,1.0,1.3,1.2) AS bm25_meta_heavy "
                "FROM retrieval_fts JOIN retrieval_docs d ON d.passage_id=retrieval_fts.passage_id "
                "WHERE retrieval_fts MATCH ? ORDER BY d.passage_id ASC", [expr],
            ).fetchall()
            matched = {}
            dfs = {}
            for term in terms:
                term_rows = self._db.execute(
                    "SELECT passage_id FROM retrieval_fts WHERE retrieval_fts MATCH ?",
                    [self._fts_expression([term])],
                ).fetchall()
                dfs[term] = len(term_rows)
                for item in term_rows:
                    matched.setdefault(item["passage_id"], set()).add(term)
            self._ablation_cache = (key, terms, rows, matched, dfs)
        candidate_count = len(rows)
        if not rows:
            return SearchPage(query, normalized_query, variant, 0, ())

        n_docs = max(self.document_count, 1)
        idfs = {term: math.log(1.0 + (n_docs - dfs.get(term, 0) + 0.5) / (dfs.get(term, 0) + 0.5))
                for term in terms}
        bm25_column = {
            "bm25_body_heavy": "bm25_body_heavy", "bm25_locator_heavy": "bm25_locator_heavy",
            "bm25_meta_heavy": "bm25_meta_heavy",
        }.get(variant, "bm25_base")
        bm25_order = sorted(rows, key=lambda row: (-float(row[bm25_column]), row["passage_id"]))
        coverage_scores: dict[str, float] = {}
        for row in rows:
            pid = row["passage_id"]
            found = matched.get(pid, set())
            weighted = 0.0
            total = 0.0
            for term in terms:
                idf = idfs[term]
                # Explicit common-word ablation: near-zero IDF terms are discounted
                # further; the candidate pool itself remains unchanged.
                term_weight = idf
                if variant == "coverage_common_suppressed" and dfs.get(term, 0) / n_docs >= 0.08:
                    term_weight *= 0.2
                total += term_weight
                if term in found:
                    weighted += term_weight
            coverage_scores[pid] = weighted / total if total else 0.0
        coverage_order = sorted(rows, key=lambda row: (-coverage_scores[row["passage_id"]], row["passage_id"]))

        raw_terms = tokenize(query, query=True)
        bigrams = [" ".join(raw_terms[i:i + 2]) for i in range(len(raw_terms) - 1)]

        def phrase_hits(row: sqlite3.Row) -> tuple[int, int, int]:
            # Adjacent query terms only. This is a ranking signal, not a relevance label.
            fields = (row["body_surface"], row["locator_surface"], row["source_surface"])
            return tuple(sum(1 for phrase in bigrams if phrase in field) for field in fields)

        row_by_id = {row["passage_id"]: row for row in rows}
        rank_bm25 = {row["passage_id"]: i for i, row in enumerate(bm25_order)}
        rank_coverage = {row["passage_id"]: i for i, row in enumerate(coverage_order)}
        topic_hint = None
        q = normalized_query
        if any(token in q for token in ("آية", "سورة", "القرآن", "تفسير")):
            topic_hint = "quran"
        elif any(token in q for token in ("حديث", "رواه", "حدثنا", "أخبرنا")):
            topic_hint = "hadith"
        elif any(token in q for token in ("حكم", "يجوز", "صلاة", "صيام", "زكاة", "فقه")):
            topic_hint = "fiqh"

        scored: list[tuple[float, str]] = []
        for row in rows:
            pid = row["passage_id"]
            bm = float(row[bm25_column])
            cov = coverage_scores[pid]
            phrase_body, phrase_locator, phrase_meta = phrase_hits(row)
            phrase_score = phrase_body * 1.0 + phrase_locator * 1.5 + phrase_meta * 0.15
            rrf = 1.0 / (60 + rank_bm25[pid] + 1) + 1.0 / (60 + rank_coverage[pid] + 1)
            score = bm
            if variant == "coverage_common_suppressed":
                score = cov
            elif variant == "phrase_boost":
                # Exact adjacency is a strong independent signal; BM25 is a
                # deterministic tie-breaker rather than a suppressor.
                score = phrase_score * 100000.0 + bm
            elif variant in {"hybrid_rrf", "hybrid_rrf_phrase", "hybrid_rrf_topic", "combined"}:
                score = rrf
                if variant in {"hybrid_rrf_phrase", "combined"}:
                    score += phrase_score * 0.002
                if variant in {"hybrid_rrf_topic", "combined"} and topic_hint:
                    source_type = str(row["work_type"] or "").lower()
                    if topic_hint == source_type:
                        score += 0.00035
            scored.append((score, pid))
        scored.sort(key=lambda item: (-item[0], item[1]))
        chosen = scored[:top_k]
        payload_rows = self._db.execute(
            "SELECT passage_id,payload FROM retrieval_docs WHERE passage_id IN (" +
            ",".join("?" for _ in chosen) + ")", [pid for _, pid in chosen]
        ).fetchall() if chosen else []
        payloads = {row["passage_id"]: json.loads(row["payload"]) for row in payload_rows}
        hits = tuple(
            SearchHit.from_payload(payloads[pid], score, variant,
                                   sorted(matched.get(pid, set())))
            for score, pid in chosen
        )
        return SearchPage(query, normalized_query, variant, candidate_count, hits)
