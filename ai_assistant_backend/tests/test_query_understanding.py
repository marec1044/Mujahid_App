from __future__ import annotations

import pytest

from app.knowledge.query_understanding import (
    UnsearchableQuestion,
    understand_question,
)
from app.knowledge.retrieval import LocalKnowledgeRetriever, RetrievalMethod


def test_formal_arabic_keeps_original_and_prepares_search_text() -> None:
    raw = "ما معنى الإيمان؟"
    result = understand_question(raw)
    assert result.original_text == raw
    assert result.search_text == "ما معنى الايمان؟"
    assert result.tokens == ("ما", "معنى", "الايمان")


def test_egyptian_colloquial_is_not_treated_as_unintelligible_or_rewritten() -> None:
    raw = "يعني إيه بر الوالدين؟"
    result = understand_question(raw)
    assert result.original_text == raw
    assert "يعني" in result.search_text
    assert "إيه" not in result.search_text
    assert "ايه" in result.search_text


def test_alef_diacritics_and_tatweel_are_normalized_only_in_search_form() -> None:
    raw = "إِنَّمَا الأَعْمَالُ ـ بالنِّيَّات"
    result = understand_question(raw)
    assert result.original_text == raw
    assert result.search_text == "انما الاعمال بالنّيات".replace("ّ", "")


def test_ya_alef_maqsura_and_ta_marbuta_are_preserved() -> None:
    result = understand_question("هداية الهدى إلى الصلاة")
    assert "الهدى" in result.tokens
    assert "هداية" in result.tokens
    assert "الصلاة" in result.tokens


def test_simple_typo_is_preserved_without_guessing_a_correction() -> None:
    raw = "ما هي اركان الايماان؟"
    result = understand_question(raw)
    assert result.original_text == raw
    assert "الايماان" in result.tokens
    assert "الايمان" not in result.tokens


def test_compound_question_is_kept_as_one_query_without_invented_split() -> None:
    raw = "ما معنى الصبر؟ وكيف أتعامل مع الغضب؟"
    result = understand_question(raw)
    assert result.original_text == raw
    assert result.search_text.count("؟") == 2
    assert result.tokens[0:3] == ("ما", "معنى", "الصبر")
    assert "الغضب" in result.tokens


def test_short_query_keeps_meaning_bearing_word() -> None:
    result = understand_question("لا")
    assert result.search_text == "لا"
    assert result.tokens == ("لا",)


@pytest.mark.parametrize("raw", ["", "   ", "ـًَُ؟!"])
def test_unsearchable_input_is_rejected_instead_of_returning_empty_query(raw: str) -> None:
    with pytest.raises(UnsearchableQuestion):
        understand_question(raw)


def test_prepared_question_flows_to_existing_retriever_and_preserves_raw_query() -> None:
    edition_id = "edition-1"
    raw_text = "إنما الأعمال بالنيات"
    record = {
        "passage": {
            "id": "passage-1",
            "source_edition_id": edition_id,
            "passage_key": "hadith:1",
            "passage_type": "hadith",
            "language_code": "ar",
            "original_text": raw_text,
            "locator": {},
            "content_sha256": "a" * 64,
        },
        "edition": {
            "id": edition_id,
            "edition_key": "edition-1",
            "edition_title": "اختبار",
            "rights_status": "approved",
            "review_status": "approved",
            "publication_status": "published",
        },
        "work": {"id": "work-1", "title": "كتاب", "work_type": "hadith"},
    }
    original_question = "إِنَّمَا الأَعْمَالُ بالنِّيَّات"
    understood = understand_question(original_question)
    retriever = LocalKnowledgeRetriever([record])
    try:
        page = retriever.search_understood(understood, method=RetrievalMethod.BM25)
        assert page.query == original_question
        assert page.hits[0].original_text == raw_text
        assert page.hits[0].passage_id == "passage-1"
    finally:
        retriever.close()
