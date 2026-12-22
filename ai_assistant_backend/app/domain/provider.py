from abc import ABC, abstractmethod

from app.domain.answer import AssistantAnswer


class ProviderError(Exception):
    """Safe, provider-neutral failures that the API can map to HTTP status codes."""


class ProviderUnavailableError(ProviderError):
    pass


class ProviderTimeoutError(ProviderError):
    pass


class ProviderRateLimitError(ProviderError):
    pass


class InvalidProviderResponseError(ProviderError):
    pass


class ProviderRequestRejectedError(ProviderError):
    """The provider rejected our request (for example, an invalid schema)."""


class ProviderInternalError(ProviderError):
    pass


class LLMProvider(ABC):
    """Provider boundary; concrete model vendors implement answer generation."""

    @abstractmethod
    async def generate_answer(self, question: str) -> AssistantAnswer:
        raise NotImplementedError
