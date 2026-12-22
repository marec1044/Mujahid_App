from fastapi import FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse

from app.domain.provider import (
    InvalidProviderResponseError,
    ProviderInternalError,
    ProviderRequestRejectedError,
    ProviderRateLimitError,
    ProviderTimeoutError,
    ProviderUnavailableError,
)


_PROVIDER_ERRORS = (
    (ProviderUnavailableError, 503, "provider_unavailable", "The answer provider is temporarily unavailable."),
    (ProviderTimeoutError, 504, "provider_timeout", "The answer provider timed out."),
    (ProviderRateLimitError, 429, "rate_limit_exceeded", "The answer provider rate limit was exceeded."),
    (InvalidProviderResponseError, 502, "invalid_provider_response", "The answer provider returned an invalid response."),
    # Keep the public error contract stable while preserving this distinction internally.
    (ProviderRequestRejectedError, 502, "invalid_provider_response", "The answer provider returned an invalid response."),
    (ProviderInternalError, 500, "internal_error", "The answer could not be generated."),
)


def register_error_handlers(app: FastAPI) -> None:
    @app.exception_handler(RequestValidationError)
    async def validation_error_handler(
        request: Request, exc: RequestValidationError
    ) -> JSONResponse:
        details = [
            {
                "field": ".".join(str(part) for part in error["loc"] if part != "body"),
                "message": error["msg"],
            }
            for error in exc.errors()
        ]
        return JSONResponse(
            status_code=422,
            content={
                "error": {
                    "code": "validation_error",
                    "message": "Request validation failed.",
                    "details": details,
                }
            },
        )

    for error_type, status_code, code, message in _PROVIDER_ERRORS:
        async def provider_error_handler(request: Request, exc: Exception,
                                        *, status_code: int = status_code,
                                        code: str = code,
                                        message: str = message) -> JSONResponse:
            return JSONResponse(
                status_code=status_code,
                content={"error": {"code": code, "message": message, "details": []}},
            )

        app.add_exception_handler(error_type, provider_error_handler)

    @app.exception_handler(Exception)
    async def unexpected_error_handler(request: Request, exc: Exception) -> JSONResponse:
        return JSONResponse(
            status_code=500,
            content={
                "error": {
                    "code": "internal_error",
                    "message": "The answer could not be generated.",
                    "details": [],
                }
            },
        )
