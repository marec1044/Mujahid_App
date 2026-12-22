from __future__ import annotations

import asyncio
import json
from pathlib import Path
from types import SimpleNamespace

from app.application.answer_question import AnswerQuestion, AnswerQuestionInput
from app.domain.answer import EvidenceAssessment, EvidenceAssessmentStatus, RetrievalStatus
from app.knowledge.query_understanding import QueryUnderstandingService, understand_question
from app.knowledge.retrieval.cloud_provider import RetrievalResult, RetrievalStatus as ProviderRetrievalStatus


FIXTURE_PATH = Path(__file__).parent / "fixtures/query_understanding/multi_query_diagnostic_cases.json"


def _fixture_hit(passage_id: str) -> SimpleNamespace:
    passage_type = "quran" if passage_id == "b5db97c2-35a9-4c21-bf91-13871c772007" else (
        "tafsir" if passage_id in {
            "9d517bb3-536a-4cd9-b517-01a69d4bb5c3",
            "16ae85f0-5feb-4cfa-8b95-894bf49c2376",
        } else "book"
    )
    return SimpleNamespace(
        passage_id=passage_id,
        passage_type=passage_type,
        original_text="Fixture-only passage; not a source quotation.",
        locator={},
        source_work={"id": "work-fixture", "title": "Fixture", "original_title": None,
                     "work_type": "fiqh" if passage_type == "book" else passage_type},
        source_edition={"id": "edition-fixture", "edition_key": "fixture", "edition_title": "Fixture"},
        quran_metadata=None,
        quran_surah=None,
        hadith_metadata=None,
        hadith_assessments=(),
    )


class _FixtureRetriever:
    def __init__(self, case: dict) -> None:
        self.case = case
        self.calls: list[tuple[tuple, object]] = []

    async def retrieve_many(self, queries, options=None):
        self.calls.append((queries, options))
        hits_by_query = {
            understand_question(text).search_text: tuple(_fixture_hit(pid) for pid in ids)
            for text, ids in self.case["stub_hits_by_auxiliary_query"].items()
        }
        output = []
        for query in queries:
            hits = hits_by_query.get(query.search_text, ())
            output.append(RetrievalResult(
                ProviderRetrievalStatus.SUCCESS if hits else ProviderRetrievalStatus.NO_RESULTS,
                query.original_text,
                hits,
                len(hits),
                0.0,
                "fixture_only",
            ))
        return tuple(output)


class _NoGenerationProvider:
    def __init__(self) -> None:
        self.assessed_ids: tuple[str, ...] = ()

    async def assess_evidence(self, question, evidence):
        self.question = question
        self.assessed_ids = tuple(item.passage_id for item in evidence)
        return EvidenceAssessment(EvidenceAssessmentStatus.insufficient)

    async def generate_answer(self, question):
        raise AssertionError("fixture test must not use ungrounded generation")

    async def generate_grounded_answer(self, question, evidence):
        raise AssertionError("insufficient fixture evidence must block generation")


def test_synthetic_query_understanding_fixtures_reach_retrieve_many_and_merge_target_ids():
    fixture = json.loads(FIXTURE_PATH.read_text(encoding="utf-8"))
    assert fixture["fixture_kind"] == "synthetic_offline_diagnostic"
    assert fixture["actual_gemini_output"] is False

    for case in fixture["cases"]:
        payload = {
            "intent": case["intent"],
            "topic": case["topic"],
            "sub_questions": [],
            "ambiguities": [],
            "needs_clarification": False,
            "clarification_question": None,
            "search_queries": case["search_queries"],
        }

        class _FixtureAnalysisProvider:
            async def analyze_question_json(self, **kwargs):
                return json.dumps(payload, ensure_ascii=False)

        question_understanding = QueryUnderstandingService(_FixtureAnalysisProvider())
        retriever = _FixtureRetriever(case)
        answer_provider = _NoGenerationProvider()
        answer = asyncio.run(AnswerQuestion(
            answer_provider, retriever, question_understanding
        ).execute(AnswerQuestionInput(case["question"])))

        assert len(retriever.calls) == 1
        queries, options = retriever.calls[0]
        assert len(queries) == 1 + len(case["search_queries"])
        assert options.top_k == 16
        assert all(query.original_text == case["question"] for query in queries)
        assert answer_provider.question == case["question"]
        assert set(answer_provider.assessed_ids) == set(case["target_passage_ids"])
        assert answer.retrieval_status is RetrievalStatus.insufficient_evidence
