from dataclasses import dataclass
import json
import logging
from typing import Any, Protocol

from app.domain.answer import (
    AnswerStatus,
    AnswerReference,
    AnswerSegment,
    AssistantAnswer,
    EvidenceAssessment,
    EvidenceAssessmentStatus,
    RetrievalStatus,
    SegmentType,
    SourceStatus,
)
from app.domain.provider import (
    InvalidProviderResponseError,
    LLMProvider,
)
from app.knowledge.query_understanding import (
    QuestionIntent,
    QueryUnderstandingResult,
    QueryUnderstandingService,
    UnderstoodQuestion,
    UnsearchableQuestion,
    understand_question,
)
from app.knowledge.retrieval.arabic_text import normalize_search_text
from app.knowledge.retrieval.cloud_provider import (
    RetrievalOptions,
    RetrievalResult,
    RetrievalStatus as ProviderRetrievalStatus,
)

logger = logging.getLogger(__name__)


@dataclass(frozen=True)
class AnswerQuestionInput:
    question: str
    conversation_history: tuple[dict[str, str], ...] = ()


@dataclass(frozen=True)
class GroundedEvidence:
    passage_id: str
    passage_type: str
    text: str
    locator: dict[str, Any]
    work_id: str
    work_title: str | None
    work_type: str
    edition_id: str
    edition_key: str | None
    edition_title: str | None
    quran_metadata: dict[str, Any] | None = None
    quran_surah: dict[str, Any] | None = None
    hadith_metadata: dict[str, Any] | None = None
    hadith_assessments: tuple[dict[str, Any], ...] = ()

    def prompt_record(self) -> dict[str, Any]:
        return {
            "evidence_id": self.passage_id,
            "passage_type": self.passage_type,
            "original_text": self.text,
            "locator": self.locator,
            "work": {"id": self.work_id, "title": self.work_title, "type": self.work_type},
            "edition": {"id": self.edition_id, "key": self.edition_key, "title": self.edition_title},
            "quran_metadata": self.quran_metadata if self.passage_type == "quran" else None,
            "quran_surah": self.quran_surah if self.passage_type == "quran" else None,
            "hadith_metadata": self.hadith_metadata if self.passage_type == "hadith" else None,
            "hadith_assessments": list(self.hadith_assessments) if self.passage_type == "hadith" else [],
        }


class EvidenceRetriever(Protocol):
    async def retrieve(
        self, query: str | UnderstoodQuestion | QueryUnderstandingResult,
        options: RetrievalOptions | None = None,
    ) -> Any: ...

    async def retrieve_many(
        self,
        queries: tuple[str | UnderstoodQuestion | QueryUnderstandingResult, ...],
        options: RetrievalOptions | None = None,
    ) -> tuple[RetrievalResult, ...]: ...


class AnswerQuestion:
    def __init__(
        self,
        provider: LLMProvider,
        retriever: EvidenceRetriever | None = None,
        query_understanding: QueryUnderstandingService | None = None,
    ) -> None:
        self._provider = provider
        self._retriever = retriever
        self._query_understanding = query_understanding or QueryUnderstandingService(None)

    async def execute(self, request: AnswerQuestionInput) -> AssistantAnswer:
        # The assistant's own identity is product behavior, not religious
        # knowledge. Answer it locally so it remains responsive when Gemini or
        # the knowledge library is unavailable.
        identity_query = normalize_search_text(request.question)
        if any(phrase in identity_query for phrase in ("ما اسمك", "ايه اسمك", "من انت", "من تكون")):
            return AssistantAnswer(
                segments=[AnswerSegment(
                    SegmentType.paragraph,
                    "أنا مساعد مجاهد الذكي، أساعدك في فهم المسائل الدينية بالاستناد إلى مكتبة المعرفة ومصادرها. اسألني عمّا تريد.",
                )],
                references=[],
                source_status=SourceStatus.unavailable,
                is_mock=False,
                retrieval_status=RetrievalStatus.not_used,
                answer_status=AnswerStatus.conversational,
            )

        contextual_question = self._with_conversation_context(
            request.question, request.conversation_history
        )

        if self._retriever is None:
            # A grounded-capable provider must never fall through to its generic
            # generation path when retrieval is absent. That path has no evidence
            # boundary, so fail closed instead of allowing an ungrounded answer.
            assess = getattr(self._provider, "assess_evidence", None)
            generate_grounded = getattr(self._provider, "generate_grounded_answer", None)
            if callable(assess) and callable(generate_grounded):
                return self._status_answer(
                    "\u062a\u0639\u0630\u0631 \u0627\u0644\u0648\u0635\u0648\u0644 \u0625\u0644\u0649 \u0627\u0644\u0623\u062f\u0644\u0629\u060c \u0644\u0630\u0644\u0643 \u0644\u0645 \u0623\u0646\u0634\u0626 \u0625\u062c\u0627\u0628\u0629 \u062f\u064a\u0646\u064a\u0629.",
                    RetrievalStatus.unavailable,
                )
            answer = await self._provider.generate_answer(request.question)
            return answer

        understood: UnderstoodQuestion | QueryUnderstandingResult | str
        try:
            analyzed = await self._query_understanding.analyze(contextual_question)
            understood = (
                analyzed if analyzed.original_text == contextual_question
                else understand_question(contextual_question)
            )
        except Exception:
            # Analysis failure must not block a valid retrieval question. Try the
            # established local normalizer; if input is unsearchable, retain raw text.
            try:
                understood = understand_question(contextual_question)
            except (UnsearchableQuestion, TypeError):
                understood = request.question

        if (
            isinstance(understood, QueryUnderstandingResult)
            and understood.intent is QuestionIntent.OTHER
        ):
            general_answer = await self._provider.generate_answer(request.question)
            return AssistantAnswer(
                segments=general_answer.segments,
                references=[],
                source_status=SourceStatus.unavailable,
                is_mock=general_answer.is_mock,
                needs_clarification=general_answer.needs_clarification,
                retrieval_status=RetrievalStatus.not_used,
                answer_status=AnswerStatus.conversational,
            )

        # A validated semantic clarification is a routing decision, not evidence.
        # A failed/local analysis never sets this flag, so fallback remains fail-closed.
        if (
            isinstance(understood, QueryUnderstandingResult)
            and understood.semantic_status == "semantic_success"
            and understood.needs_clarification
            and understood.clarification_question
        ):
            return self._status_answer(
                understood.clarification_question,
                RetrievalStatus.clarification_required,
                answer_status=AnswerStatus.clarification_required,
                needs_clarification=True,
            )

        # QueryUnderstandingResult carries the raw wording and its search_text.
        search_queries = self._search_queries(understood, contextual_question)
        retrieval_queries: list[str | UnderstoodQuestion | QueryUnderstandingResult] = []
        for index, query in enumerate(search_queries):
            if index == 0:
                retrieval_queries.append(understood)
            else:
                normalized = understand_question(query)
                retrieval_queries.append(UnderstoodQuestion(
                    original_text=contextual_question,
                    search_text=normalized.search_text,
                    tokens=normalized.tokens,
                ))

        retrieve_many = getattr(self._retriever, "retrieve_many", None)
        query_results: list[RetrievalResult] = []
        # Give evidence assessment the same candidate depth for every intent.
        # Search quality should not depend on a fragile intent classification,
        # and multi-query merging must preserve the full candidate budget.
        retrieval_top_k = 16
        logger.info(
            "assistant_retrieval_start intent=%s analysis_status=%s query_count=%d top_k=%d",
            understood.intent.value if isinstance(understood, QueryUnderstandingResult) else "local_surface",
            understood.semantic_status if isinstance(understood, QueryUnderstandingResult) else "local_fallback",
            len(retrieval_queries),
            retrieval_top_k,
        )
        if callable(retrieve_many):
            try:
                query_results.extend(await retrieve_many(
                    tuple(retrieval_queries), RetrievalOptions(top_k=retrieval_top_k)
                ))
            except Exception as exc:
                query_results.extend(
                    RetrievalResult(
                        status=ProviderRetrievalStatus.UNAVAILABLE,
                        query=contextual_question,
                        hits=(),
                        candidate_count=0,
                        cache_age_seconds=None,
                        refresh_outcome="query_failed",
                        failure_category=type(exc).__name__,
                    )
                    for _query in retrieval_queries
                )
        else:
            # Compatibility for test and adapter retrievers that expose only the
            # existing single-query interface.
            for retrieval_query in retrieval_queries:
                try:
                    query_results.append(await self._retriever.retrieve(
                        retrieval_query, RetrievalOptions(top_k=retrieval_top_k)
                    ))
                except Exception as exc:
                    query_results.append(RetrievalResult(
                        status=ProviderRetrievalStatus.UNAVAILABLE,
                        query=contextual_question,
                        hits=(),
                        candidate_count=0,
                        cache_age_seconds=None,
                        refresh_outcome="query_failed",
                        failure_category=type(exc).__name__,
                    ))

        if len(query_results) < len(retrieval_queries):
            query_results.extend(
                RetrievalResult(
                    status=ProviderRetrievalStatus.UNAVAILABLE,
                    query=request.question,
                    hits=(),
                    candidate_count=0,
                    cache_age_seconds=None,
                    refresh_outcome="missing_query_result",
                    failure_category="missing_query_result",
                )
                for _ in range(len(retrieval_queries) - len(query_results))
            )
        elif len(query_results) > len(retrieval_queries):
            query_results = query_results[:len(retrieval_queries)]

        result = self._merge_retrieval_results(
            query_results, contextual_question, top_k=retrieval_top_k
        )
        hit_types = sorted({hit.passage_type for hit in result.hits})
        logger.info(
            "assistant_retrieval_result status=%s candidates=%d hits=%d hit_types=%s cache_age_seconds=%s",
            result.status.value,
            result.candidate_count,
            len(result.hits),
            ",".join(hit_types) if hit_types else "none",
            None if result.cache_age_seconds is None else round(result.cache_age_seconds, 1),
        )
        if result.partial_failure:
            logger.warning(
                "retrieval_multi_query_partial_failure failed_queries=%d total_queries=%d",
                result.requested_query_count - result.successful_query_count,
                result.requested_query_count,
            )
        if result.status in {ProviderRetrievalStatus.UNAVAILABLE, ProviderRetrievalStatus.CACHE_ERROR}:
            return self._status_answer(
                "تعذر الوصول إلى مصادر المعرفة الآن. لم أُنشئ إجابة دينية دون استرجاع الأدلة.",
                RetrievalStatus.unavailable,
                answer_status=AnswerStatus.abstained,
            )
        if result.status is ProviderRetrievalStatus.NO_RESULTS or not result.hits:
            return self._status_answer(
                "لم أعثر على مقاطع مناسبة في المكتبة للإجابة عن هذا السؤال.",
                RetrievalStatus.no_results,
                answer_status=AnswerStatus.abstained,
            )

        evidence = tuple(self._to_evidence(hit) for hit in result.hits)
        assess = getattr(self._provider, "assess_evidence", None)
        generate = getattr(self._provider, "generate_grounded_answer", None)
        if assess is None or generate is None:
            return self._status_answer(
                "تعذر التحقق من كفاية الأدلة؛ لذلك لم أُنشئ إجابة جازمة.",
                RetrievalStatus.insufficient_evidence,
            )

        assessment = await assess(contextual_question, evidence)
        if not isinstance(assessment, EvidenceAssessment):
            raise InvalidProviderResponseError("Evidence assessment returned an invalid response.")
        logger.info(
            "assistant_evidence_assessment status=%s accepted_count=%d",
            assessment.status.value,
            len(assessment.accepted_evidence_ids),
        )
        candidate_ids = {item.passage_id for item in evidence}
        accepted_ids = assessment.accepted_evidence_ids
        if len(set(accepted_ids)) != len(accepted_ids) or any(item not in candidate_ids for item in accepted_ids):
            raise InvalidProviderResponseError("Evidence assessment cited an unknown or duplicate passage.")
        if assessment.status is EvidenceAssessmentStatus.clarification_required:
            if accepted_ids:
                raise InvalidProviderResponseError("Clarification assessment cannot accept evidence.")
            return self._status_answer(
                "أحتاج إلى توضيح المقصود قبل البحث عن الأدلة المناسبة.",
                RetrievalStatus.clarification_required,
                answer_status=AnswerStatus.clarification_required,
                needs_clarification=True,
            )
        if assessment.status is EvidenceAssessmentStatus.insufficient:
            if accepted_ids:
                raise InvalidProviderResponseError("Insufficient assessment cannot accept evidence.")
            return self._status_answer(
                "المقاطع المتاحة لا تكفي للإجابة بثقة. أستطيع المساعدة إذا حدّدت المقصود أكثر.",
                RetrievalStatus.insufficient_evidence,
                answer_status=AnswerStatus.abstained,
            )
        if assessment.status is EvidenceAssessmentStatus.conflicting:
            if accepted_ids:
                raise InvalidProviderResponseError("Conflicting assessment cannot accept evidence for generation.")
            return self._status_answer(
                "تتضمن المقاطع المتاحة اختلافًا يحتاج إلى عرضٍ متأنٍ؛ لم أُصدر خلاصة جازمة.",
                RetrievalStatus.conflicting_evidence,
                answer_status=AnswerStatus.abstained,
            )
        if assessment.status is not EvidenceAssessmentStatus.sufficient:
            raise InvalidProviderResponseError("Evidence assessment returned an invalid status.")
        if not accepted_ids:
            raise InvalidProviderResponseError("Sufficient assessment must accept at least one passage.")

        accepted_evidence = tuple(item for item in evidence if item.passage_id in set(accepted_ids))
        answer = await generate(contextual_question, accepted_evidence)
        if answer.references:
            raise InvalidProviderResponseError("Answer generation must not create reference records.")
        allowed_ids = set(accepted_ids)
        segment_ids = [item for segment in answer.segments for item in segment.evidence_ids]
        used_ids = tuple(dict.fromkeys(segment_ids))
        if (not answer.segments or any(not segment.evidence_ids for segment in answer.segments)
                or not used_ids or any(item not in allowed_ids for item in used_ids)
                or set(answer.used_evidence_ids) != set(used_ids)):
            return self._status_answer(
                "تعذر ربط الإجابة بمقاطع محددة من المكتبة، لذلك لم أعرضها بوصفها إجابة موثقة.",
                RetrievalStatus.insufficient_evidence,
            )
        by_id = {item.passage_id: item for item in accepted_evidence}
        references = [self._reference(by_id[passage_id]) for passage_id in used_ids]
        return AssistantAnswer(
            segments=answer.segments,
            references=references,
            source_status=SourceStatus.available,
            is_mock=answer.is_mock,
            needs_clarification=answer.needs_clarification,
            retrieval_status=RetrievalStatus.sufficient,
            answer_status=(
                AnswerStatus.clarification_required if answer.needs_clarification else AnswerStatus.answered
            ),
            used_evidence_ids=used_ids,
        )

    @staticmethod
    def _to_evidence(hit: Any) -> GroundedEvidence:
        return GroundedEvidence(
            passage_id=hit.passage_id,
            passage_type=hit.passage_type,
            text=hit.original_text,
            locator=hit.locator or {},
            work_id=hit.source_work["id"],
            work_title=hit.source_work.get("title") or hit.source_work.get("original_title"),
            work_type=hit.source_work["work_type"],
            edition_id=hit.source_edition["id"],
            edition_key=hit.source_edition.get("edition_key"),
            edition_title=hit.source_edition.get("edition_title"),
            quran_metadata=hit.quran_metadata if hit.passage_type == "quran" else None,
            quran_surah=hit.quran_surah if hit.passage_type == "quran" else None,
            hadith_metadata=hit.hadith_metadata if hit.passage_type == "hadith" else None,
            hadith_assessments=hit.hadith_assessments if hit.passage_type == "hadith" else (),
        )

    @staticmethod
    def _reference(evidence: GroundedEvidence) -> AnswerReference:
        title = evidence.work_title or evidence.work_type
        edition = evidence.edition_title or evidence.edition_key or evidence.edition_id
        position = json.dumps(evidence.locator, ensure_ascii=False, sort_keys=True) if evidence.locator else None
        hadith = evidence.hadith_metadata or {}
        quran = evidence.quran_metadata or {}

        def clean_text(value: Any) -> str | None:
            return value.strip() if isinstance(value, str) and value.strip() else None

        return AnswerReference(
            title=title,
            details=f"{edition} · {evidence.passage_type}",
            is_mock=False,
            source_id=evidence.passage_id,
            source_work_id=evidence.work_id,
            source_edition_id=evidence.edition_id,
            quoted_text=evidence.text,
            position=position,
            source_type=evidence.passage_type,
            work_type=evidence.work_type,
            locator=evidence.locator or None,
            hadith_number=clean_text(hadith.get("hadith_number")),
            numbering_scheme=clean_text(hadith.get("numbering_scheme")),
            book_reference=clean_text(hadith.get("book_reference")),
            chapter_reference=clean_text(hadith.get("chapter_reference")),
            surah_number=quran.get("surah_number") if isinstance(quran.get("surah_number"), int) else None,
            ayah_number=quran.get("ayah_number") if isinstance(quran.get("ayah_number"), int) else None,
        )

    @staticmethod
    def _status_answer(
        message: str,
        status: RetrievalStatus,
        *,
        answer_status: AnswerStatus = AnswerStatus.abstained,
        needs_clarification: bool = False,
    ) -> AssistantAnswer:
        return AssistantAnswer(
            segments=[AnswerSegment(type=SegmentType.paragraph, text=message)],
            references=[],
            source_status=SourceStatus.unavailable,
            is_mock=False,
            needs_clarification=needs_clarification,
            retrieval_status=status,
            answer_status=answer_status,
        )

    @staticmethod
    def _search_queries(
        understood: UnderstoodQuestion | QueryUnderstandingResult | str,
        original_question: str,
        *,
        max_queries: int = 5,
    ) -> tuple[str, ...]:
        """Return primary search_text then distinct, bounded auxiliary queries."""
        primary = understood.search_text if not isinstance(understood, str) else understood
        candidates = [primary]
        if isinstance(understood, QueryUnderstandingResult):
            candidates.extend(understood.search_queries)

        selected: list[str] = []
        seen: set[tuple[str, ...]] = set()
        for index, candidate in enumerate(candidates):
            if not isinstance(candidate, str) or not candidate.strip():
                continue
            if index > 0 and len(candidate) > 500:
                continue
            try:
                key = understand_question(normalize_search_text(candidate)).tokens
            except UnsearchableQuestion:
                continue
            if not key or key in seen:
                continue
            seen.add(key)
            selected.append(candidate.strip())
            if len(selected) >= max_queries:
                break

        # A usable raw query remains a last-resort primary if normalization
        # produced no lexical terms. It does not add an auxiliary search.
        if not selected and original_question.strip():
            return (original_question,)
        return tuple(selected)

    @staticmethod
    def _merge_retrieval_results(
        results: list[RetrievalResult], original_question: str, *, top_k: int
    ) -> RetrievalResult:
        if not results:
            return RetrievalResult(
                ProviderRetrievalStatus.UNAVAILABLE, original_question, (), 0, None,
                "no_query_results", "no_query_results", 0, 0, True, (),
            )

        successful = [
            result for result in results
            if result.status in {ProviderRetrievalStatus.SUCCESS, ProviderRetrievalStatus.NO_RESULTS}
        ]
        failed = len(successful) != len(results)
        seen_ids: set[str] = set()
        merged_hits = []
        max_rank = max((len(result.hits) for result in successful), default=0)
        # Rank-based round-robin: each query contributes in rank order. The
        # first occurrence wins, preserving that SearchHit and its raw score.
        for rank in range(max_rank):
            for result in successful:
                if rank >= len(result.hits):
                    continue
                hit = result.hits[rank]
                if hit.passage_id in seen_ids:
                    continue
                seen_ids.add(hit.passage_id)
                merged_hits.append(hit)
                if len(merged_hits) >= top_k:
                    break
            if len(merged_hits) >= top_k:
                break

        primary = results[0]
        if not successful:
            status = (ProviderRetrievalStatus.CACHE_ERROR
                      if primary.status is ProviderRetrievalStatus.CACHE_ERROR
                      else ProviderRetrievalStatus.UNAVAILABLE)
        else:
            status = ProviderRetrievalStatus.SUCCESS if merged_hits else ProviderRetrievalStatus.NO_RESULTS
        return RetrievalResult(
            status=status,
            query=original_question,
            hits=tuple(merged_hits),
            # Keep candidate_count as the primary-query count; the per-query
            # counts are separately retained and are never summed across BM25 runs.
            candidate_count=primary.candidate_count,
            cache_age_seconds=primary.cache_age_seconds,
            refresh_outcome=primary.refresh_outcome,
            failure_category=("partial_query_failure" if failed else primary.failure_category),
            requested_query_count=len(results),
            successful_query_count=len(successful),
            partial_failure=failed,
            query_candidate_counts=tuple(
                result.candidate_count if result.status in {
                    ProviderRetrievalStatus.SUCCESS, ProviderRetrievalStatus.NO_RESULTS
                } else None
                for result in results
            ),
            query_failure_categories=tuple(
                None if result.status in {
                    ProviderRetrievalStatus.SUCCESS, ProviderRetrievalStatus.NO_RESULTS
                } else result.failure_category or result.status.value
                for result in results
            ),
        )

    @staticmethod
    def _with_conversation_context(
        question: str, history: tuple[dict[str, str], ...]
    ) -> str:
        clean: list[dict[str, str]] = []
        for item in history[-8:]:
            role, text = item.get("role"), item.get("text", "").strip()
            if role not in {"user", "assistant"} or not text:
                continue
            clean.append({"role": role, "text": text[:2000]})
        if not clean:
            return question
        # The history is context only; current user wording remains explicit and
        # is not repeated in the transmitted history by the Flutter client.
        transcript = "\n".join(
            f"{item['role']}: {item['text']}" for item in clean
        )
        return f"سياق المحادثة السابق (للفهم فقط):\n{transcript}\nالسؤال الحالي: {question}"
