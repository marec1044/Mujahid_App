"""Firebase ID token validation for the hosted assistant API."""

from __future__ import annotations

import os
from functools import lru_cache
from typing import Any

import jwt
from fastapi import Depends, HTTPException, Request, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from jwt import PyJWKClient, PyJWKClientError

_bearer = HTTPBearer(auto_error=False)
_FIREBASE_JWKS_URL = (
    "https://www.googleapis.com/service_accounts/v1/jwk/"
    "securetoken@system.gserviceaccount.com"
)


@lru_cache(maxsize=1)
def _key_client() -> PyJWKClient:
    return PyJWKClient(_FIREBASE_JWKS_URL, cache_keys=True, timeout=5)


def require_assistant_team_member(
    request: Request,
    credentials: HTTPAuthorizationCredentials | None = Depends(_bearer),
) -> dict[str, Any] | None:
    if not request.app.state.assistant_auth_required:
        return None

    project_id = os.getenv("FIREBASE_PROJECT_ID", "").strip()
    allowed_emails = {
        item.strip().casefold()
        for item in os.getenv("ASSISTANT_ALLOWED_EMAILS", "").split(",")
        if item.strip()
    }
    if not project_id or not allowed_emails:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Assistant team access is not configured.",
        )
    if credentials is None or credentials.scheme.casefold() != "bearer":
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="A Firebase sign-in is required.",
            headers={"WWW-Authenticate": "Bearer"},
        )

    try:
        signing_key = _key_client().get_signing_key_from_jwt(credentials.credentials)
        claims = jwt.decode(
            credentials.credentials,
            signing_key.key,
            algorithms=["RS256"],
            audience=project_id,
            issuer=f"https://securetoken.google.com/{project_id}",
            options={"require": ["exp", "iat", "sub", "email"]},
        )
    except PyJWKClientError as error:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Unable to verify Firebase sign-in right now.",
        ) from error
    except jwt.InvalidTokenError as error:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Firebase sign-in is invalid or expired.",
            headers={"WWW-Authenticate": "Bearer"},
        ) from error

    email = str(claims.get("email", "")).strip().casefold()
    if claims.get("email_verified") is not True or email not in allowed_emails:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="This account is not approved for the assistant.",
        )
    return claims
