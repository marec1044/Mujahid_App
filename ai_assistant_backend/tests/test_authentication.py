from datetime import datetime, timedelta, timezone
from types import SimpleNamespace

import jwt
import pytest
from fastapi import HTTPException
from fastapi.security import HTTPAuthorizationCredentials

from app.api import authentication


@pytest.fixture
def firebase_key_pair():
    from cryptography.hazmat.primitives.asymmetric import rsa

    private_key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    return private_key, private_key.public_key()


def _request(auth_required=True):
    return SimpleNamespace(app=SimpleNamespace(state=SimpleNamespace(assistant_auth_required=auth_required)))


def _token(private_key, **overrides):
    now = datetime.now(timezone.utc)
    claims = {
        "sub": "firebase-user-1",
        "iat": now,
        "exp": now + timedelta(minutes=5),
        "aud": "mujahid-project",
        "iss": "https://securetoken.google.com/mujahid-project",
        "email": "member@example.com",
        "email_verified": True,
    }
    claims.update(overrides)
    return jwt.encode(claims, private_key, algorithm="RS256", headers={"kid": "test-key"})


def _configure(monkeypatch, key_client):
    monkeypatch.setenv("FIREBASE_PROJECT_ID", "mujahid-project")
    monkeypatch.setattr(authentication, "_key_client", lambda: key_client)


def test_valid_firebase_token_is_accepted_without_email_allowlist(monkeypatch, firebase_key_pair):
    private_key, public_key = firebase_key_pair
    _configure(monkeypatch, SimpleNamespace(get_signing_key_from_jwt=lambda token: SimpleNamespace(key=public_key)))
    monkeypatch.delenv("ASSISTANT_ALLOWED_EMAILS", raising=False)
    token = _token(private_key)

    claims = authentication.require_authenticated_firebase_user(
        _request(), HTTPAuthorizationCredentials(scheme="Bearer", credentials=token)
    )

    assert claims["email"] == "member@example.com"


@pytest.mark.parametrize(
    "claims,expected_status",
    [
        ({"aud": "other-project"}, 401),
        ({"iss": "https://securetoken.google.com/other-project"}, 401),
        ({"exp": datetime.now(timezone.utc) - timedelta(minutes=1)}, 401),
    ],
)
def test_invalid_firebase_claims_are_rejected(monkeypatch, firebase_key_pair, claims, expected_status):
    private_key, public_key = firebase_key_pair
    _configure(monkeypatch, SimpleNamespace(get_signing_key_from_jwt=lambda token: SimpleNamespace(key=public_key)))
    token = _token(private_key, **claims)

    with pytest.raises(HTTPException) as error:
        authentication.require_authenticated_firebase_user(
            _request(), HTTPAuthorizationCredentials(scheme="Bearer", credentials=token)
        )

    assert error.value.status_code == expected_status


def test_missing_credentials_are_rejected(monkeypatch):
    _configure(monkeypatch, None)

    with pytest.raises(HTTPException) as error:
        authentication.require_authenticated_firebase_user(_request(), None)

    assert error.value.status_code == 401


def test_missing_hosted_auth_configuration_fails_closed(monkeypatch):
    monkeypatch.delenv("FIREBASE_PROJECT_ID", raising=False)
    monkeypatch.delenv("ASSISTANT_ALLOWED_EMAILS", raising=False)

    with pytest.raises(HTTPException) as error:
        authentication.require_authenticated_firebase_user(_request(), None)

    assert error.value.status_code == 503


def test_explicit_local_test_app_bypasses_hosted_auth(monkeypatch):
    monkeypatch.delenv("FIREBASE_PROJECT_ID", raising=False)
    monkeypatch.delenv("ASSISTANT_ALLOWED_EMAILS", raising=False)

    assert authentication.require_authenticated_firebase_user(_request(False), None) is None
