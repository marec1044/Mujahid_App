from __future__ import annotations

import pytest

from app.knowledge.retrieval import LocalKnowledgeRetriever, RetrievalMethod
from app.knowledge.retrieval.arabic_text import normalize_search_text, search_terms


def record(pid: str, text: str, *, work_type: str = "hadith") -> dict:
    edition_id = f"edition-{work_type}"
    return {
        "passage": {
            "id": pid,
            "source_edition_id": edition_id,
            "passage_key": f"key-{pid}",
            "passage_type": "hadith" if work_type == "hadith" else "tafsir",
            "language_code": "ar",
            "original_text": text,
            "locator": {"heading_breadcrumb": ["كتاب الاختبار", "باب النية"]},
            "content_sha256": "a" * 64,
        },
        "edition": {
            "id": edition_id,
            "source_work_id": f"work-{work_type}",
            "edition_key": f"edition-key-{work_type}",
            "edition_title": "طبعة اختبارية",
            "publisher": None,
            "editor_or_verifier": None,
            "publication_year": None,
            "source_uri": None,
            "license_name": None,
            "license_uri": None,
            "rights_status": "approved",
            "review_status": "approved",
            "publication_status": "published",
        },
        "work": {
            "id": f"work-{work_type}",
            "title": f"مصدر {work_type}",
            "original_title": None,
            "author_display": "مؤلف",
            "language_code": "ar",
            "work_type": work_type,
        },
        "quran_metadata": None,
        "quran_surah": None,
        "hadith_metadata": {"hadith_number": "1"} if work_type == "hadith" else None,
        "hadith_assessments": [],
    }


def test_arabic_search_normalization_does_not_modify_source_text() -> None:
    assert normalize_search_text("إِنَّمَا الأَعْمَالُ") == "انما الاعمال"
    raw = "إِنَّمَا الأَعْمَالُ بِالنِّيَّاتِ"
    index = LocalKnowledgeRetriever([record("p1", raw)])
    try:
        hit = index.search("انما الأعمال بالنيات", method=RetrievalMethod.BM25).hits[0]
        assert hit.original_text == raw
    finally:
        index.close()


def test_search_only_variants_cover_common_clitics_and_attached_pronouns() -> None:
    terms = set(search_terms("بالعبادة والاستعانة وماؤه"))
    assert {"عبادة", "استعانة", "ماء"}.issubset(terms)


@pytest.mark.parametrize("method", [RetrievalMethod.BM25, RetrievalMethod.LEXICAL_COVERAGE])
def test_both_search_methods_retrieve_arabic_passage_and_keep_identity(method: RetrievalMethod) -> None:
    raw = "إِنَّمَا الأَعْمَالُ بِالنِّيَّاتِ، وَإِنَّمَا لِكُلِّ امْرِئٍ مَا نَوَى."
    index = LocalKnowledgeRetriever([
        record("p1", "الجار له حق في الإحسان إليه."),
        record("p2", raw),
    ])
    try:
        page = index.search("انما الأعمال بالنيات", method=method, top_k=5)
        assert page.candidate_count == 1
        assert page.hits[0].passage_id == "p2"
        assert page.hits[0].passage_key == "key-p2"
        assert page.hits[0].source_edition["edition_key"] == "edition-key-hadith"
        assert page.hits[0].source_work["work_type"] == "hadith"
        assert page.hits[0].hadith_metadata == {"hadith_number": "1"}
        assert page.hits[0].original_text == raw
        assert index.candidate_matches("انما الأعمال بالنيات", {"p2", "p1"}) == {"p2"}
    finally:
        index.close()


def test_work_type_filter_is_applied_before_ranking() -> None:
    index = LocalKnowledgeRetriever([
        record("h1", "الإيمان والعمل الصالح", work_type="hadith"),
        record("t1", "الإيمان والعمل الصالح", work_type="tafsir"),
    ])
    try:
        page = index.search("الإيمان والعمل الصالح", work_types={"tafsir"})
        assert page.candidate_count == 1
        assert [hit.passage_id for hit in page.hits] == ["t1"]
    finally:
        index.close()


def test_ineligible_editions_are_rejected_from_local_index() -> None:
    row = record("p1", "نص")
    row["edition"]["publication_status"] = "draft"
    with pytest.raises(ValueError, match="Ineligible edition"):
        LocalKnowledgeRetriever([row])


def test_ranking_ablations_keep_same_candidate_pool_and_passage_identity() -> None:
    index = LocalKnowledgeRetriever([
        record("p1", "ط§ظ„ط§ظٹظ…ط§ظ† ط¨ط§ظ„ظ„ظ‡ ظˆط±ط³ظ„ظ‡"),
        record("p2", "ظ…ظ† ط­ط³ظ† ط¥ط³ظ„ط§ظ… ط§ظ„ظ…ط±ط، طھط±ظƒظ‡ ظ…ط§ ظ„ط§ ظٹط¹ظ†ظٹظ‡"),
    ])
    try:
        baseline = index.rank_ablation("ط§ظ„ط¥ظٹظ…ط§ظ† ط¨ط§ظ„ظ„ظ‡", variant="bm25_base", top_k=2)
        for variant in ("coverage_common_suppressed", "phrase_boost", "hybrid_rrf", "combined"):
            page = index.rank_ablation("ط§ظ„ط¥ظٹظ…ط§ظ† ط¨ط§ظ„ظ„ظ‡", variant=variant, top_k=2)
            assert page.candidate_count == baseline.candidate_count
            assert all(hit.passage_id in index.passage_ids for hit in page.hits)
            assert all(hit.source_edition["edition_key"] is not None for hit in page.hits)
        assert [hit.passage_id for hit in baseline.hits] == [
            hit.passage_id for hit in index.search("ط§ظ„ط¥ظٹظ…ط§ظ† ط¨ط§ظ„ظ„ظ‡", method=RetrievalMethod.BM25, top_k=2).hits
        ]
    finally:
        index.close()
