import os
from contextlib import asynccontextmanager
from pathlib import Path
from typing import AsyncIterator

from dotenv import load_dotenv
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.api.errors import register_error_handlers
from app.api.routes import router
from app.application.answer_question import AnswerQuestion
from app.domain.provider import LLMProvider
from app.knowledge.retrieval.cloud_provider import CloudKnowledgeRetrievalProvider, create_cloud_retrieval_provider
from app.knowledge.query_understanding import QueryUnderstandingService
from app.infrastructure.gemini_provider import GeminiProvider
from app.infrastructure.mock_provider import MockProvider

load_dotenv()
BACKEND_ROOT = Path(__file__).resolve().parents[1]


def build_provider_from_environment() -> LLMProvider:
    # An unconfigured backend must never present fixture answers as live output.
    # Mock mode remains available only when explicitly selected for tests.
    provider_name = os.getenv("AI_PROVIDER", "gemini").strip().lower()
    if provider_name == "mock":
        return MockProvider()
    if provider_name != "gemini":
        raise RuntimeError("AI_PROVIDER must be either 'mock' or 'gemini'.")

    api_key = os.getenv("GEMINI_API_KEY", "").strip()
    if not api_key:
        raise RuntimeError("GEMINI_API_KEY must be configured when AI_PROVIDER=gemini.")

    model = os.getenv("GEMINI_MODEL", "gemini-3.8-flash").strip()
    try:
        timeout_seconds = float(os.getenv("GEMINI_TIMEOUT_SECONDS", "90"))
    except ValueError:
        raise RuntimeError("GEMINI_TIMEOUT_SECONDS must be a number.") from None

    return GeminiProvider(
        api_key=api_key,
        model=model,
        timeout_seconds=timeout_seconds,
    )


def create_app(
    provider: LLMProvider | None = None,
    retrieval_provider: CloudKnowledgeRetrievalProvider | None = None,
    query_understanding_service: QueryUnderstandingService | None = None,
) -> FastAPI:
    resolved_provider = provider if provider is not None else build_provider_from_environment()
    resolved_query_understanding = query_understanding_service or QueryUnderstandingService(resolved_provider)

    @asynccontextmanager
    async def lifespan(application: FastAPI) -> AsyncIterator[None]:
        active_retriever = retrieval_provider
        if active_retriever is None and provider is None and isinstance(resolved_provider, GeminiProvider):
            active_retriever = create_cloud_retrieval_provider(BACKEND_ROOT)
        application.state.retrieval_provider = active_retriever
        application.state.answer_question = AnswerQuestion(
            resolved_provider, active_retriever, resolved_query_understanding
        )
        try:
            yield
        finally:
            close = getattr(active_retriever, "aclose", None)
            if close is not None:
                await close()
            close_provider = getattr(resolved_provider, "aclose", None)
            if close_provider is not None:
                await close_provider()

    application = FastAPI(
        title="Mujahid AI Backend",
        version="0.2.0",
        lifespan=lifespan,
    )
    application.state.answer_question = AnswerQuestion(
        resolved_provider, retrieval_provider, resolved_query_understanding
    )
    application.state.provider = resolved_provider
    application.state.retrieval_provider = retrieval_provider
    # The answer use case and app state share one analysis service backed by the
    # same provider selected through AI_PROVIDER.
    application.state.query_understanding = resolved_query_understanding
    application.state.assistant_auth_required = provider is None
    register_error_handlers(application)
    application.include_router(router)
    allowed_origins = tuple(
        origin.strip()
        for origin in os.getenv("ASSISTANT_CORS_ALLOW_ORIGINS", "").split(",")
        if origin.strip()
    )
    if allowed_origins:
        application.add_middleware(
            CORSMiddleware,
            allow_origins=list(allowed_origins),
            allow_credentials=False,
            allow_methods=["GET", "POST", "OPTIONS"],
            allow_headers=["Authorization", "Content-Type"],
        )
    return application


app = create_app()
