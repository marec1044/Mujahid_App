from types import SimpleNamespace

from fastapi.testclient import TestClient

from app.application.answer_question import AnswerQuestion, AnswerQuestionInput
from app.domain.answer import AnswerReference, EvidenceAssessment, EvidenceAssessmentStatus, RetrievalStatus
from app.domain.provider import (
    InvalidProviderResponseError,
    LLMProvider,
    ProviderTimeoutError,
)
from app.infrastructure.mock_provider import MockProvider
from app.infrastructure.gemini_provider import GeminiProvider
from app.knowledge.query_understanding import QueryUnderstandingService, QuestionIntent
from app.knowledge.retrieval.cloud_provider import (
    RetrievalResult,
    RetrievalStatus as ProviderRetrievalStatus,
)
from app.main import create_app
import app.main as main_module


def make_hit(passage_id="passage-1", passage_type="tafsir"):
    return SimpleNamespace(
        passage_id=passage_id,
        passage_type=passage_type,
        original_text="The source passage text.",
        locator={"page": 12, "chapter": "A"},
        source_work={"id": "work-1", "title": "A source", "original_title": None, "work_type": "tafsir"},
        source_edition={"id": "edition-1", "edition_key": "edition-v1", "edition_title": "Edition One"},
        quran_metadata={"surah_number": 2, "ayah_number": 10} if passage_type == "quran" else None,
        quran_surah={"name_arabic": "Surah"} if passage_type == "quran" else None,
        hadith_metadata={"hadith_number": "12"} if passage_type == "hadith" else None,
        hadith_assessments=({"grade": "example"},) if passage_type == "hadith" else (),
    )


class FakeRetriever:
    def __init__(self, status, hits=()):
        self.status = status
        self.hits = hits
        self.queries = []

    async def retrieve(self, query, options=None):
        self.queries.append((query, options))
        return RetrievalResult(self.status, query, tuple(self.hits), len(self.hits), 0, "success")


class GroundedProvider(LLMProvider):
    def __init__(self, assessment="sufficient", evidence_ids=("passage-1",), accepted_ids=None,
                 generated_references=()):
        self.assessment = assessment
        self.evidence_ids = evidence_ids
        self.accepted_ids = tuple(accepted_ids if accepted_ids is not None else evidence_ids)
        self.generated_references = tuple(generated_references)
        self.calls = []

    async def generate_answer(self, question):
        raise AssertionError("retrieval path must not call ungrounded generation")

    async def assess_evidence(self, question, evidence):
        self.calls.append(("assess", question, evidence))
        status = EvidenceAssessmentStatus(self.assessment)
        accepted = (self.accepted_ids if status is EvidenceAssessmentStatus.sufficient else ())
        return EvidenceAssessment(status, tuple(accepted))

    async def generate_grounded_answer(self, question, evidence):
        self.calls.append(("generate", question, evidence))
        from app.domain.answer import AnswerSegment, AssistantAnswer, SegmentType, SourceStatus
        return AssistantAnswer(
            [AnswerSegment(SegmentType.paragraph, "Grounded explanation.", self.evidence_ids)],
            references=list(self.generated_references),
            source_status=SourceStatus.available,
            is_mock=False,
            used_evidence_ids=self.evidence_ids,
        )


async def execute(provider, retriever):
    return await AnswerQuestion(provider, retriever).execute(AnswerQuestionInput("Explain this source."))


def test_retrieval_unavailable_is_distinct_and_never_generates():
    provider = GroundedProvider()
    answer = __import__("asyncio").run(execute(provider, FakeRetriever(ProviderRetrievalStatus.UNAVAILABLE)))
    assert answer.retrieval_status is RetrievalStatus.unavailable
    assert not provider.calls


def test_missing_retriever_fails_closed_for_grounded_provider_without_generation():
    provider = GroundedProvider()
    answer = __import__("asyncio").run(
        AnswerQuestion(provider, retriever=None).execute(
            AnswerQuestionInput("Explain this source.")
        )
    )
    assert answer.retrieval_status is RetrievalStatus.unavailable
    assert answer.references == []
    assert answer.used_evidence_ids == ()
    assert not provider.calls


def test_no_results_is_distinct_and_never_generates():
    provider = GroundedProvider()
    answer = __import__("asyncio").run(execute(provider, FakeRetriever(ProviderRetrievalStatus.NO_RESULTS)))
    assert answer.retrieval_status is RetrievalStatus.no_results
    assert not answer.references and not provider.calls


def test_insufficient_or_conflicting_evidence_blocks_generation():
    for assessment, expected in (("insufficient", RetrievalStatus.insufficient_evidence),
                                 ("conflicting", RetrievalStatus.conflicting_evidence)):
        provider = GroundedProvider(assessment=assessment)
        answer = __import__("asyncio").run(execute(provider, FakeRetriever(ProviderRetrievalStatus.SUCCESS, [make_hit()])))
        assert answer.retrieval_status is expected
        assert [call[0] for call in provider.calls] == ["assess"]


def test_clarification_is_a_distinct_disposition_from_insufficient_evidence():
    provider = GroundedProvider(assessment="clarification_required")
    answer = __import__("asyncio").run(execute(provider, FakeRetriever(ProviderRetrievalStatus.SUCCESS, [make_hit()])))
    assert answer.retrieval_status is RetrievalStatus.clarification_required
    assert answer.answer_status.value == "clarification_required"
    assert answer.needs_clarification is True
    assert [call[0] for call in provider.calls] == ["assess"]


def test_assistant_identity_uses_semantic_general_route():
    class OtherIntentService:
        async def analyze(self, question):
            result = await QueryUnderstandingService(None).analyze(question)
            return result.model_copy(update={"intent": QuestionIntent.OTHER})

    class GeneralProvider(LLMProvider):
        async def generate_answer(self, question):
            from app.domain.answer import AnswerSegment, AssistantAnswer, SegmentType
            return AssistantAnswer([AnswerSegment(SegmentType.paragraph, "أنا مجاهد، مساعدك.")], is_mock=False)

    class MustNotRetrieve:
        async def retrieve(self, query, options=None):
            raise AssertionError("general conversation must bypass RAG")

    answer = __import__("asyncio").run(
        AnswerQuestion(GeneralProvider(), MustNotRetrieve(), OtherIntentService()).execute(
            AnswerQuestionInput("ما اسمك؟")
        )
    )
    assert answer.answer_status.value == "conversational"
    assert answer.retrieval_status is RetrievalStatus.not_used
    assert "مجاهد" in answer.segments[0].text


def test_assistant_identity_is_available_without_gemini_or_retrieval():
    class MustNotCallProvider(LLMProvider):
        async def generate_answer(self, question):
            raise AssertionError("assistant identity should be answered locally")

    class MustNotRetrieve:
        async def retrieve(self, query, options=None):
            raise AssertionError("assistant identity should bypass RAG")

    answer = __import__("asyncio").run(
        AnswerQuestion(MustNotCallProvider(), MustNotRetrieve()).execute(
            AnswerQuestionInput("ما اسمك؟")
        )
    )
    assert answer.answer_status.value == "conversational"
    assert answer.retrieval_status is RetrievalStatus.not_used
    assert "مساعد مجاهد الذكي" in answer.segments[0].text


def test_semantic_clarification_is_returned_before_search():
    class ClarificationService:
        async def analyze(self, question):
            result = await QueryUnderstandingService(None).analyze(question)
            return result.model_copy(update={
                "semantic_status": "semantic_success",
                "needs_clarification": True,
                "clarification_question": "هل تقصد زكاة المال أم ذهبًا؟",
            })

    class MustNotRetrieve:
        async def retrieve(self, query, options=None):
            raise AssertionError("clarification must happen before retrieval")

    answer = __import__("asyncio").run(
        AnswerQuestion(GroundedProvider(), MustNotRetrieve(), ClarificationService()).execute(
            AnswerQuestionInput("كم زكاة مالي؟")
        )
    )
    assert answer.answer_status.value == "clarification_required"
    assert answer.needs_clarification
    assert answer.segments[0].text == "هل تقصد زكاة المال أم ذهبًا؟"


def test_other_intent_uses_general_model_without_religious_retrieval():
    class OtherIntentService:
        async def analyze(self, question):
            result = await QueryUnderstandingService(None).analyze(question)
            return result.model_copy(update={"intent": QuestionIntent.OTHER})

    class GeneralProvider(LLMProvider):
        def __init__(self):
            self.generated = []

        async def generate_answer(self, question):
            from app.domain.answer import AnswerSegment, AssistantAnswer, SegmentType
            self.generated.append(question)
            return AssistantAnswer([AnswerSegment(SegmentType.paragraph, "General answer.")], is_mock=False)

    class MustNotRetrieve:
        async def retrieve(self, query, options=None):
            raise AssertionError("non-religious query must bypass RAG")

    provider = GeneralProvider()
    answer = __import__("asyncio").run(
        AnswerQuestion(provider, MustNotRetrieve(), OtherIntentService()).execute(
            AnswerQuestionInput("What is an API?")
        )
    )
    assert answer.answer_status.value == "conversational"
    assert answer.retrieval_status is RetrievalStatus.not_used
    assert provider.generated == ["What is an API?"]


def test_followup_context_reaches_evidence_assessment_and_answer_generation():
    provider = GroundedProvider()
    request = AnswerQuestionInput(
        "\u0623\u0631\u064a\u062f\u0647\u0627 \u0628\u062a\u0641\u0633\u064a\u0631 \u0627\u0644\u0633\u0639\u062f\u064a",
        conversation_history=(
            {"role": "user", "text": "\u0645\u0627 \u062a\u0641\u0633\u064a\u0631 \u0622\u064a\u0629 \u0627\u0644\u0643\u0631\u0633\u064a\u061f"},
            {"role": "assistant", "text": "\u0634\u0631\u062d \u0633\u0627\u0628\u0642 \u0645\u062e\u062a\u0635\u0631."},
        ),
    )
    __import__("asyncio").run(
        AnswerQuestion(provider, FakeRetriever(ProviderRetrievalStatus.SUCCESS, [make_hit()])).execute(request)
    )
    assert len(provider.calls) == 2
    for call in provider.calls:
        assert "\u0622\u064a\u0629 \u0627\u0644\u0643\u0631\u0633\u064a" in call[1]
        assert "\u0623\u0631\u064a\u062f\u0647\u0627 \u0628\u062a\u0641\u0633\u064a\u0631 \u0627\u0644\u0633\u0639\u062f\u064a" in call[1]


def test_sufficient_evidence_generates_and_references_only_returned_passage_ids():
    provider = GroundedProvider()
    answer = __import__("asyncio").run(execute(provider, FakeRetriever(ProviderRetrievalStatus.SUCCESS, [make_hit()])))
    assert answer.retrieval_status is RetrievalStatus.sufficient
    assert [call[0] for call in provider.calls] == ["assess", "generate"]
    assert len(answer.references) == 1
    reference = answer.references[0]
    assert reference.source_id == "passage-1"
    assert reference.quoted_text == "The source passage text."
    assert reference.title == "A source"
    assert answer.used_evidence_ids == ("passage-1",)


def test_only_assessment_accepted_subset_is_passed_to_generation():
    provider = GroundedProvider(evidence_ids=("passage-2",), accepted_ids=("passage-2",))
    retriever = FakeRetriever(ProviderRetrievalStatus.SUCCESS, [make_hit("passage-1"), make_hit("passage-2")])
    answer = __import__("asyncio").run(execute(provider, retriever))
    assessed = provider.calls[0][2]
    generated = provider.calls[1][2]
    assert {item.passage_id for item in assessed} == {"passage-1", "passage-2"}
    assert [item.passage_id for item in generated] == ["passage-2"]
    assert [item.source_id for item in answer.references] == ["passage-2"]


def test_generation_is_blocked_when_a_segment_has_no_accepted_evidence_id():
    provider = GroundedProvider(evidence_ids=(), accepted_ids=("passage-1",))
    answer = __import__("asyncio").run(execute(provider, FakeRetriever(ProviderRetrievalStatus.SUCCESS, [make_hit()])))
    assert answer.retrieval_status is RetrievalStatus.insufficient_evidence
    assert answer.references == []


def test_unverified_generated_segment_becomes_insufficient_evidence():
    class RejectedGroundedProvider(GroundedProvider):
        async def generate_grounded_answer(self, question, evidence):
            self.calls.append(("generate", question, evidence))
            from app.domain.answer import AssistantAnswer, SourceStatus
            return AssistantAnswer([], references=[], source_status=SourceStatus.unavailable, is_mock=False)

    provider = RejectedGroundedProvider()
    answer = __import__("asyncio").run(
        execute(provider, FakeRetriever(ProviderRetrievalStatus.SUCCESS, [make_hit()]))
    )
    assert answer.retrieval_status is RetrievalStatus.insufficient_evidence
    assert answer.answer_status.value == "abstained"
    assert answer.segments and not answer.references


def test_assessment_timeout_prevents_generation():
    class TimedOutProvider(GroundedProvider):
        async def assess_evidence(self, question, evidence):
            self.calls.append(("assess", question, evidence))
            raise ProviderTimeoutError("assessment timed out")

    provider = TimedOutProvider()
    import pytest
    with pytest.raises(ProviderTimeoutError):
        __import__("asyncio").run(execute(provider, FakeRetriever(ProviderRetrievalStatus.SUCCESS, [make_hit()])))
    assert [call[0] for call in provider.calls] == ["assess"]


def test_model_cannot_create_reference_to_unretrieved_passage():
    provider = GroundedProvider(evidence_ids=("invented-id",), accepted_ids=("passage-1",))
    answer = __import__("asyncio").run(execute(provider, FakeRetriever(ProviderRetrievalStatus.SUCCESS, [make_hit()])))
    assert answer.retrieval_status is RetrievalStatus.insufficient_evidence
    assert answer.references == []


def test_clear_social_message_bypasses_retriever_and_provider():
    class GeneralProvider:
        async def generate_answer(self, question):
            from app.domain.answer import AnswerSegment, AssistantAnswer, SegmentType
            return AssistantAnswer([AnswerSegment(SegmentType.paragraph, "General response.")], is_mock=False)

        async def assess_evidence(self, question, evidence):
            raise AssertionError("social reply must not assess evidence")

        async def generate_grounded_answer(self, question, evidence):
            raise AssertionError("social reply must not generate with provider")

    class MustNotCallRetriever:
        async def retrieve(self, query, options=None):
            raise AssertionError("social reply must not retrieve")

    class MustNotCallUnderstanding:
        async def analyze(self, question):
            result = await QueryUnderstandingService(None).analyze(question)
            return result.model_copy(update={"intent": QuestionIntent.OTHER})

    import asyncio
    answer = asyncio.run(AnswerQuestion(
        GeneralProvider(), MustNotCallRetriever(), MustNotCallUnderstanding()
    ).execute(AnswerQuestionInput("أحبك")))
    assert answer.answer_status.value == "conversational"
    assert answer.retrieval_status is RetrievalStatus.not_used
    assert answer.references == []
    assert answer.segments[0].text == "General response."


def test_general_greetings_use_provider_after_semantic_classification():
    import asyncio

    class MustNotCall:
        async def generate_answer(self, question):
            from app.domain.answer import AnswerSegment, AssistantAnswer, SegmentType
            return AssistantAnswer([AnswerSegment(SegmentType.paragraph, "General response.")], is_mock=False)

    class OtherIntentService:
        async def analyze(self, question):
            result = await QueryUnderstandingService(None).analyze(question)
            return result.model_copy(update={"intent": QuestionIntent.OTHER})

    class MustNotRetrieve:
        async def retrieve(self, query, options=None):
            raise AssertionError("general greetings must bypass RAG")

    for question in ("شكرًا", "السلام عليكم", "صباح الخير", "جزاك الله خيرًا"):
        answer = asyncio.run(AnswerQuestion(
            MustNotCall(), MustNotRetrieve(), OtherIntentService()
        ).execute(AnswerQuestionInput(question)))
        assert answer.answer_status.value == "conversational"
        assert answer.retrieval_status is RetrievalStatus.not_used
        assert answer.references == []
        assert answer.segments[0].text == "General response."


def test_mixed_compliment_and_religious_question_keeps_full_original_question():
    import asyncio

    question = "أحبك، ما حكم الزكاة؟"
    retriever = FakeRetriever(ProviderRetrievalStatus.SUCCESS, [make_hit()])
    provider = GroundedProvider(assessment="insufficient")
    asyncio.run(AnswerQuestion(provider, retriever).execute(AnswerQuestionInput(question)))
    assert retriever.queries[0][0].original_text == question
    assert provider.calls[0][1] == question


def test_thanks_with_religious_question_is_not_swallowed():
    import asyncio

    question = "شكرًا، هل يجوز كذا؟"
    retriever = FakeRetriever(ProviderRetrievalStatus.SUCCESS, [make_hit()])
    provider = GroundedProvider(assessment="insufficient")
    answer = asyncio.run(AnswerQuestion(provider, retriever).execute(AnswerQuestionInput(question)))
    assert answer.answer_status.value == "abstained"
    assert retriever.queries[0][0].original_text == question
    assert provider.calls[0][1] == question


def test_ambiguous_or_question_shaped_message_is_not_classified_as_social():
    import asyncio

    question = "أحبك؟"
    retriever = FakeRetriever(ProviderRetrievalStatus.NO_RESULTS)
    answer = asyncio.run(AnswerQuestion(GroundedProvider(), retriever).execute(AnswerQuestionInput(question)))
    assert answer.answer_status.value == "abstained"
    assert retriever.queries[0][0].original_text == question


def test_query_understanding_runs_before_retrieval_and_preserves_original_for_answer():
    import asyncio
    import json

    from app.knowledge.query_understanding import QueryUnderstandingService, understand_question

    order = []
    raw_question = "إِنَّمَا الأعمال بالنيّات؟"

    class LocalAnalysisProvider:
        async def analyze_question_json(self, **kwargs):
            order.append("understanding")
            return json.dumps({
                "intent": "request_explanation", "topic": "النية", "sub_questions": [],
                "ambiguities": [], "needs_clarification": False,
                "clarification_question": None, "search_queries": ["الأعمال والنيات"],
            }, ensure_ascii=False)

    class OrderedRetriever(FakeRetriever):
        async def retrieve(self, query, options=None):
            order.append("retrieval")
            return await super().retrieve(query, options)

    retriever = OrderedRetriever(ProviderRetrievalStatus.NO_RESULTS)
    provider = GroundedProvider()
    answer = asyncio.run(AnswerQuestion(
        provider, retriever, QueryUnderstandingService(LocalAnalysisProvider())
    ).execute(AnswerQuestionInput(raw_question)))

    prepared = retriever.queries[0][0]
    assert order == ["understanding", "retrieval", "retrieval"]
    assert prepared.original_text == raw_question
    assert prepared.search_text == understand_question(raw_question).search_text
    assert prepared.search_text != prepared.original_text
    assert answer.retrieval_status is RetrievalStatus.no_results
    assert not provider.calls


def test_query_understanding_failure_uses_local_fallback_and_does_not_block_retrieval():
    import asyncio

    class BrokenAnalysis:
        async def analyze(self, question):
            raise RuntimeError("sanitized test failure")

    question = "ما معنى الإيمان؟"
    retriever = FakeRetriever(ProviderRetrievalStatus.NO_RESULTS)
    answer = asyncio.run(AnswerQuestion(
        GroundedProvider(), retriever, BrokenAnalysis()
    ).execute(AnswerQuestionInput(question)))
    prepared = retriever.queries[0][0]
    assert prepared.original_text == question
    assert prepared.search_text == "ما معنى الايمان؟"
    assert answer.retrieval_status is RetrievalStatus.no_results


def test_validated_model_clarification_prevents_retrieval():
    import asyncio
    import json

    from app.knowledge.query_understanding import QueryUnderstandingService

    class AmbiguousAnalysisProvider:
        async def analyze_question_json(self, **kwargs):
            return json.dumps({
                "intent": "unknown", "topic": None, "sub_questions": [],
                "ambiguities": ["possible ambiguity"], "needs_clarification": True,
                "clarification_question": "ما المسألة؟", "search_queries": ["المسألة"],
            }, ensure_ascii=False)

    retriever = FakeRetriever(ProviderRetrievalStatus.NO_RESULTS)
    answer = asyncio.run(AnswerQuestion(
        GroundedProvider(), retriever, QueryUnderstandingService(AmbiguousAnalysisProvider())
    ).execute(AnswerQuestionInput("هل يجوز هذا؟")))
    assert answer.retrieval_status is RetrievalStatus.clarification_required
    assert answer.answer_status.value == "clarification_required"
    assert answer.segments[0].text == "ما المسألة؟"
    assert retriever.queries == []


def _query_result(original="raw question", search_text="base query", search_queries=()):
    from app.knowledge.query_understanding import QueryUnderstandingResult, QuestionIntent

    return QueryUnderstandingResult(
        original_text=original, search_text=search_text, tokens=tuple(search_text.split()),
        intent=QuestionIntent.UNKNOWN, topic=None, sub_questions=(), ambiguities=(),
        needs_clarification=False, clarification_question=None,
        search_queries=tuple(search_queries or (search_text,)), semantic_status="semantic_success",
    )


def test_multi_query_cleanup_deduplicates_after_normalization_and_caps_at_five():
    from app.application.answer_question import AnswerQuestion as UseCase

    result = _query_result(
        search_text="الأعمال والنيات؟",
        search_queries=(
            "الأعمال والنيات",  # same as primary after query normalization
            "النوايا في العمل",
            "النوايا في العمل؟",  # duplicate auxiliary after normalization
            "معنى النية",
            "العمل بالنية",
            "استعلام سادس يجب إسقاطه",
        ),
    )
    queries = UseCase._search_queries(result, result.original_text)
    assert queries == (
        "الأعمال والنيات؟", "النوايا في العمل", "معنى النية", "العمل بالنية", "استعلام سادس يجب إسقاطه"
    )
    assert len(queries) == 5
    digit_queries = UseCase._search_queries(
        _query_result(search_text="زكاة ٣ كيلو", search_queries=("زكاة 3 كيلو",)), "raw"
    )
    assert len(digit_queries) == 1


def test_multi_query_execution_searches_primary_and_valid_auxiliaries_only():
    import asyncio

    class PreparedOnly:
        async def analyze(self, question):
            return _query_result(
                original=question, search_text="base query",
                search_queries=("base query؟", "aux one", "aux two", "aux three", "aux four", "aux five"),
            )

    retriever = FakeRetriever(ProviderRetrievalStatus.NO_RESULTS)
    answer = asyncio.run(AnswerQuestion(
        GroundedProvider(), retriever, PreparedOnly()
    ).execute(AnswerQuestionInput("raw question")))
    assert len(retriever.queries) == 5
    assert [call[0].search_text for call in retriever.queries] == [
        "base query", "aux one", "aux two", "aux three", "aux four"
    ]
    assert all(call[0].original_text == "raw question" for call in retriever.queries)
    assert answer.retrieval_status is RetrievalStatus.no_results


def test_batch_retriever_is_called_once_for_multi_query_request():
    import asyncio

    class PreparedOnly:
        async def analyze(self, question):
            return _query_result(original=question, search_text="base", search_queries=("base", "aux"))

    class BatchRetriever:
        def __init__(self):
            self.batches = []

        async def retrieve(self, query, options=None):
            raise AssertionError("batch interface should be used")

        async def retrieve_many(self, queries, options=None):
            self.batches.append((queries, options))
            return tuple(
                RetrievalResult(ProviderRetrievalStatus.NO_RESULTS, "raw", (), 0, 0.0, "success")
                for _ in queries
            )

    retriever = BatchRetriever()
    answer = asyncio.run(AnswerQuestion(
        GroundedProvider(), retriever, PreparedOnly()
    ).execute(AnswerQuestionInput("raw")))
    assert len(retriever.batches) == 1
    queries, options = retriever.batches[0]
    assert [item.search_text for item in queries] == ["base", "aux"]
    assert options.top_k == 16
    assert answer.retrieval_status is RetrievalStatus.no_results


def test_all_intents_use_same_candidate_budget_for_evidence_assessment():
    import asyncio

    class PreparedTafsir:
        async def analyze(self, question):
            result = _query_result(
                original=question,
                search_text="تفسير آية الكرسي السعدي",
                search_queries=("تفسير آية الكرسي السعدي",),
            )
            return result.model_copy(update={"intent": QuestionIntent.REQUEST_TAFSIR})

    class BatchRetriever:
        def __init__(self):
            self.options = None

        async def retrieve_many(self, queries, options=None):
            self.options = options
            return tuple(
                RetrievalResult(ProviderRetrievalStatus.NO_RESULTS, "raw", (), 0, 0.0, "success")
                for _ in queries
            )

    retriever = BatchRetriever()
    answer = asyncio.run(AnswerQuestion(
        GroundedProvider(), retriever, PreparedTafsir()
    ).execute(AnswerQuestionInput("أريد تفسير آية الكرسي للسعدي")))
    assert retriever.options.top_k == 16
    assert answer.retrieval_status is RetrievalStatus.no_results


def test_round_robin_merge_is_stable_deduplicated_and_does_not_compare_bm25_scores():
    from app.application.answer_question import AnswerQuestion as UseCase

    first_a = SimpleNamespace(passage_id="a", score=0.01, source_work={"title": "A"})
    first_b = SimpleNamespace(passage_id="b", score=0.02, source_work={"title": "B"})
    second_a = SimpleNamespace(passage_id="a", score=99999.0, source_work={"title": "duplicate A"})
    second_c = SimpleNamespace(passage_id="c", score=99998.0, source_work={"title": "C"})
    q1 = RetrievalResult(ProviderRetrievalStatus.SUCCESS, "q1", (first_a, first_b), 100, 1.0, "success")
    q2 = RetrievalResult(ProviderRetrievalStatus.SUCCESS, "q2", (second_a, second_c), 200, 1.0, "success")

    merged = UseCase._merge_retrieval_results([q1, q2], "original question", top_k=3)
    repeated = UseCase._merge_retrieval_results([q1, q2], "original question", top_k=3)
    assert [hit.passage_id for hit in merged.hits] == ["a", "b", "c"]
    assert [hit.passage_id for hit in repeated.hits] == [hit.passage_id for hit in merged.hits]
    assert len({hit.passage_id for hit in merged.hits}) == len(merged.hits)
    assert merged.hits[0] is first_a
    assert merged.hits[0].source_work["title"] == "A"
    assert merged.hits[0].score == 0.01
    assert merged.query == "original question"
    assert merged.candidate_count == 100
    assert merged.query_candidate_counts == (100, 200)


def test_round_robin_merge_applies_final_top_k_and_keeps_first_ranked_duplicate():
    from app.application.answer_question import AnswerQuestion as UseCase

    left = [SimpleNamespace(passage_id=item, score=score) for item, score in (("a", 0.1), ("b", 0.2))]
    right = [SimpleNamespace(passage_id=item, score=score) for item, score in (("c", 5000.0), ("a", 9000.0))]
    merged = UseCase._merge_retrieval_results([
        RetrievalResult(ProviderRetrievalStatus.SUCCESS, "l", tuple(left), 2, 0, "success"),
        RetrievalResult(ProviderRetrievalStatus.SUCCESS, "r", tuple(right), 2, 0, "success"),
    ], "raw", top_k=2)
    assert [hit.passage_id for hit in merged.hits] == ["a", "c"]
    assert len(merged.hits) == 2
    assert merged.hits[0] is left[0]


def test_partial_query_failure_preserves_successes_and_marks_incomplete_result():
    from app.application.answer_question import AnswerQuestion as UseCase

    hit = SimpleNamespace(passage_id="kept", score=2.0)
    failed = RetrievalResult(
        ProviderRetrievalStatus.UNAVAILABLE, "raw", (), 0, None, "query_failed", "TimeoutError"
    )
    succeeded = RetrievalResult(ProviderRetrievalStatus.SUCCESS, "raw", (hit,), 17, 1.0, "success")
    merged = UseCase._merge_retrieval_results([failed, succeeded], "raw", top_k=8)
    assert merged.status is ProviderRetrievalStatus.SUCCESS
    assert merged.hits == (hit,)
    assert merged.partial_failure is True
    assert merged.requested_query_count == 2
    assert merged.successful_query_count == 1
    assert merged.query_candidate_counts == (None, 17)
    assert merged.query_failure_categories == ("TimeoutError", None)


def test_multi_query_candidates_still_require_evidence_sufficiency_before_generation():
    import asyncio

    class PreparedOnly:
        async def analyze(self, question):
            return _query_result(
                original=question, search_text="unsupported topic", search_queries=("related wording",)
            )

    retriever = FakeRetriever(
        ProviderRetrievalStatus.SUCCESS,
        [make_hit("unproven-candidate")],
    )
    provider = GroundedProvider(assessment="insufficient")
    answer = asyncio.run(AnswerQuestion(
        provider, retriever, PreparedOnly()
    ).execute(AnswerQuestionInput("unsupported question")))
    assert answer.retrieval_status is RetrievalStatus.insufficient_evidence
    assert [call[0] for call in provider.calls] == ["assess"]


def test_no_auxiliary_query_keeps_single_primary_search():
    from app.application.answer_question import AnswerQuestion as UseCase
    from app.knowledge.query_understanding import understand_question

    prepared = understand_question("ما معنى الصبر؟")
    assert UseCase._search_queries(prepared, prepared.original_text) == (prepared.search_text,)


def test_generation_cannot_supply_reference_metadata_instead_of_source_record():
    forged = AnswerReference("Invented work", "Invented position", source_id="passage-1")
    provider = GroundedProvider(generated_references=(forged,))
    import pytest
    with pytest.raises(InvalidProviderResponseError):
        __import__("asyncio").run(execute(provider, FakeRetriever(ProviderRetrievalStatus.SUCCESS, [make_hit()])))


def test_prompt_record_keeps_quran_and_hadith_metadata_separate():
    from app.application.answer_question import AnswerQuestion as UseCase
    quran = UseCase._to_evidence(make_hit("quran-1", "quran")).prompt_record()
    hadith = UseCase._to_evidence(make_hit("hadith-1", "hadith")).prompt_record()
    assert quran["quran_metadata"]["ayah_number"] == 10
    assert quran["hadith_metadata"] is None and not quran["hadith_assessments"]
    assert hadith["hadith_metadata"]["hadith_number"] == "12"
    assert hadith["quran_metadata"] is None and hadith["quran_surah"] is None


def test_answer_endpoint_exposes_additive_retrieval_status_and_cloud_citation():
    retriever = FakeRetriever(ProviderRetrievalStatus.SUCCESS, [make_hit()])
    provider = GroundedProvider()
    app = create_app(provider=provider, retrieval_provider=retriever)
    with TestClient(app) as client:
        response = client.post("/v1/assistant/answer", json={"question": "Explain this source."})
    assert response.status_code == 200
    body = response.json()
    assert body["retrievalStatus"] == "sufficient"
    assert body["sourceStatus"] == "available"
    assert body["references"][0]["sourceId"] == "passage-1"
    assert body["references"][0]["sourceWorkId"] == "work-1"
    assert body["references"][0]["sourceEditionId"] == "edition-1"
    assert body["references"][0]["sourceType"] == "tafsir"
    assert body["references"][0]["locator"] == {"page": 12, "chapter": "A"}
    assert body["references"][0]["quotedText"] == "The source passage text."


def test_mock_mode_keeps_existing_non_retrieval_flow():
    with TestClient(create_app(MockProvider())) as client:
        body = client.post("/v1/assistant/answer", json={"question": "What is patience?"}).json()
    assert body["retrievalStatus"] == "not_used"
    assert body["isMock"] is True


def test_gemini_application_creates_cloud_retriever_in_lifespan_without_network(monkeypatch):
    provider = GeminiProvider(api_key="test-key", model="test-model", client=object())
    retriever = FakeRetriever(ProviderRetrievalStatus.NO_RESULTS)
    monkeypatch.setattr(main_module, "build_provider_from_environment", lambda: provider)
    monkeypatch.setattr(main_module, "create_cloud_retrieval_provider", lambda _root: retriever)
    application = create_app()
    with TestClient(application):
        assert application.state.retrieval_provider is retriever
        assert application.state.answer_question._retriever is retriever
