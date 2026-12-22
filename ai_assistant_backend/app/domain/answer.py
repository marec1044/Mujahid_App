from dataclasses import dataclass, field
from enum import Enum


class SegmentType(str, Enum):
    heading = "heading"
    paragraph = "paragraph"
    bullet = "bullet"
    quotation = "quotation"
    quranVerse = "quranVerse"
    hadith = "hadith"
    explanation = "explanation"


class SourceStatus(str, Enum):
    available = "available"
    unavailable = "unavailable"


class RetrievalStatus(str, Enum):
    not_used = "not_used"
    unavailable = "unavailable"
    no_results = "no_results"
    insufficient_evidence = "insufficient_evidence"
    conflicting_evidence = "conflicting_evidence"
    clarification_required = "clarification_required"
    sufficient = "sufficient"


class AnswerStatus(str, Enum):
    not_used = "not_used"
    conversational = "conversational"
    answered = "answered"
    clarification_required = "clarification_required"
    abstained = "abstained"


class EvidenceAssessmentStatus(str, Enum):
    sufficient = "sufficient"
    insufficient = "insufficient"
    conflicting = "conflicting"
    clarification_required = "clarification_required"


@dataclass(frozen=True)
class EvidenceAssessment:
    status: EvidenceAssessmentStatus
    accepted_evidence_ids: tuple[str, ...] = ()


@dataclass(frozen=True)
class AnswerSegment:
    type: SegmentType
    text: str
    evidence_ids: tuple[str, ...] = ()


@dataclass(frozen=True)
class AnswerReference:
    title: str
    details: str
    is_mock: bool = True
    source_id: str | None = None
    source_work_id: str | None = None
    source_edition_id: str | None = None
    quoted_text: str | None = None
    position: str | None = None
    source_type: str | None = None
    work_type: str | None = None
    locator: dict[str, object] | None = None
    hadith_number: str | None = None
    numbering_scheme: str | None = None
    book_reference: str | None = None
    chapter_reference: str | None = None
    surah_number: int | None = None
    ayah_number: int | None = None


@dataclass(frozen=True)
class AssistantAnswer:
    segments: list[AnswerSegment]
    references: list[AnswerReference] = field(default_factory=list)
    source_status: SourceStatus = SourceStatus.unavailable
    is_mock: bool = True
    needs_clarification: bool = False
    retrieval_status: RetrievalStatus = RetrievalStatus.not_used
    answer_status: AnswerStatus = AnswerStatus.not_used
    used_evidence_ids: tuple[str, ...] = ()
