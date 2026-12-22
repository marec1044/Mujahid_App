from typing import Literal

from pydantic import BaseModel, ConfigDict, Field, StrictStr, model_validator

from app.domain.answer import AnswerStatus, RetrievalStatus, SegmentType, SourceStatus


class ConversationMessageSchema(BaseModel):
    model_config = ConfigDict(str_strip_whitespace=True, extra="forbid")

    role: Literal["user", "assistant"]
    text: StrictStr = Field(min_length=1, max_length=2000)


class AnswerRequest(BaseModel):
    model_config = ConfigDict(str_strip_whitespace=True, extra="forbid")

    question: StrictStr = Field(min_length=3, max_length=2000)
    conversationHistory: list[ConversationMessageSchema] = Field(default_factory=list, max_length=8)


class AnswerSegmentSchema(BaseModel):
    type: SegmentType
    text: str
    evidenceIds: list[str] | None = None

    @model_validator(mode="after")
    def validate_evidence_ids(self) -> "AnswerSegmentSchema":
        if self.evidenceIds is not None and (
            not self.evidenceIds or any(not item.strip() for item in self.evidenceIds)
            or len(set(self.evidenceIds)) != len(self.evidenceIds)
        ):
            raise ValueError("evidenceIds must be a non-empty list of unique IDs when provided")
        return self


class AnswerReferenceSchema(BaseModel):
    model_config = ConfigDict(populate_by_name=True)

    title: str
    details: str
    isMock: bool
    sourceId: str | None = None
    sourceWorkId: str | None = None
    sourceEditionId: str | None = None
    quotedText: str | None = None
    position: str | None = None
    sourceType: str | None = None
    workType: str | None = None
    locator: dict[str, object] | None = None
    hadithNumber: str | None = None
    numberingScheme: str | None = None
    bookReference: str | None = None
    chapterReference: str | None = None
    surahNumber: int | None = None
    ayahNumber: int | None = None

    @model_validator(mode="after")
    def validate_nonempty_optional_fields(self) -> "AnswerReferenceSchema":
        for value in (self.sourceId, self.sourceWorkId, self.sourceEditionId, self.quotedText,
                      self.position, self.sourceType, self.workType, self.hadithNumber,
                      self.numberingScheme, self.bookReference, self.chapterReference):
            if value is not None and not value.strip():
                raise ValueError("optional reference strings must be non-empty when provided")
        if self.locator == {}:
            raise ValueError("empty locator must be omitted")
        return self
class AnswerResponse(BaseModel):
    segments: list[AnswerSegmentSchema]
    references: list[AnswerReferenceSchema]
    sourceStatus: SourceStatus
    isMock: bool
    needsClarification: bool
    retrievalStatus: RetrievalStatus = RetrievalStatus.not_used
    answerStatus: AnswerStatus = AnswerStatus.not_used

    @model_validator(mode="after")
    def validate_response_consistency(self) -> "AnswerResponse":
        if self.answerStatus is AnswerStatus.answered:
            if (self.retrievalStatus is not RetrievalStatus.sufficient
                    or self.sourceStatus is not SourceStatus.available or self.needsClarification):
                raise ValueError("answered responses require sufficient evidence and no clarification request")
            if not self.segments or any(not item.evidenceIds for item in self.segments):
                raise ValueError("every answer segment must cite accepted evidence")
            segment_ids = {item for segment in self.segments for item in (segment.evidenceIds or [])}
            ordered_reference_ids = [reference.sourceId for reference in self.references]
            reference_ids = set(ordered_reference_ids)
            if (not self.references or None in reference_ids
                    or len(reference_ids) != len(ordered_reference_ids) or segment_ids != reference_ids):
                raise ValueError("references must exactly match segment evidence IDs")
            if any(not reference.sourceWorkId or not reference.sourceEditionId for reference in self.references):
                raise ValueError("grounded references require source work and edition IDs")
        elif self.answerStatus is AnswerStatus.clarification_required:
            if not self.needsClarification:
                raise ValueError("clarification_required must set needsClarification")
        elif self.answerStatus is AnswerStatus.abstained:
            if (self.sourceStatus is not SourceStatus.unavailable or self.references
                    or any(segment.evidenceIds for segment in self.segments) or self.needsClarification):
                raise ValueError("abstained responses cannot expose citations or claim evidence")
        elif self.answerStatus is AnswerStatus.conversational:
            if (self.retrievalStatus is not RetrievalStatus.not_used
                    or self.sourceStatus is not SourceStatus.unavailable
                    or self.references or self.needsClarification
                    or any(segment.evidenceIds for segment in self.segments)):
                raise ValueError("conversational responses cannot claim retrieval or evidence")
        return self
