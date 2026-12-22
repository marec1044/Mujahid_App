from app.domain.answer import AnswerSegment, AssistantAnswer, SegmentType, SourceStatus
from app.domain.provider import LLMProvider


class MockProvider(LLMProvider):
    async def generate_answer(self, question: str) -> AssistantAnswer:
        del question
        return AssistantAnswer(
            segments=[
                AnswerSegment(
                    type=SegmentType.heading,
                    text="\u0646\u0645\u0648\u0630\u062c \u062a\u062c\u0631\u064a\u0628\u064a \u0644\u0644\u0639\u0631\u0636",
                ),
                AnswerSegment(
                    type=SegmentType.paragraph,
                    text="\u0647\u0630\u0647 \u0627\u0633\u062a\u062c\u0627\u0628\u0629 \u062a\u062c\u0631\u064a\u0628\u064a\u0629 \u0644\u0627 \u062a\u0645\u062b\u0644 \u0625\u062c\u0627\u0628\u0629 \u062f\u064a\u0646\u064a\u0629 \u0645\u0648\u062b\u0642\u0629.",
                ),
            ],
            references=[],
            source_status=SourceStatus.unavailable,
            is_mock=True,
            needs_clarification=False,
        )
