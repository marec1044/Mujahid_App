from fastapi import APIRouter, Depends, Request

from app.api.authentication import require_authenticated_firebase_user
from app.application.answer_question import AnswerQuestion, AnswerQuestionInput
from app.domain.answer import AssistantAnswer
from app.schemas.assistant import (
    AnswerReferenceSchema,
    AnswerRequest,
    AnswerResponse,
    AnswerSegmentSchema,
)

router = APIRouter()


def get_answer_question(request: Request) -> AnswerQuestion:
    return request.app.state.answer_question


@router.get("/health")
async def health() -> dict[str, str]:
    return {"status": "ok"}


@router.post(
    "/v1/assistant/answer",
    response_model=AnswerResponse,
    response_model_exclude_none=True,
)
async def answer_question(
    payload: AnswerRequest,
    use_case: AnswerQuestion = Depends(get_answer_question),
    _identity: dict | None = Depends(require_authenticated_firebase_user),
) -> AnswerResponse:
    answer = await use_case.execute(AnswerQuestionInput(
        question=payload.question,
        conversation_history=tuple(
            {"role": item.role, "text": item.text} for item in payload.conversationHistory
        ),
    ))
    return _to_http_response(answer)


def _to_http_response(answer: AssistantAnswer) -> AnswerResponse:
    return AnswerResponse(
        segments=[AnswerSegmentSchema(
            type=item.type,
            text=item.text,
            evidenceIds=list(item.evidence_ids) if item.evidence_ids else None,
        )
                  for item in answer.segments],
        references=[
            AnswerReferenceSchema(
                title=item.title,
                details=item.details,
                isMock=item.is_mock,
                sourceId=item.source_id,
                sourceWorkId=item.source_work_id,
                sourceEditionId=item.source_edition_id,
                quotedText=item.quoted_text,
                position=item.position,
                sourceType=item.source_type,
                workType=item.work_type,
                locator=item.locator,
                hadithNumber=item.hadith_number,
                numberingScheme=item.numbering_scheme,
                bookReference=item.book_reference,
                chapterReference=item.chapter_reference,
                surahNumber=item.surah_number,
                ayahNumber=item.ayah_number,
            )
            for item in answer.references
        ],
        sourceStatus=answer.source_status,
        isMock=answer.is_mock,
        needsClarification=answer.needs_clarification,
        retrievalStatus=answer.retrieval_status,
        answerStatus=answer.answer_status,
    )
