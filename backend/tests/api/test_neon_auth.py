import time
from types import SimpleNamespace

from authlib.jose import JsonWebKey, JsonWebToken
from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey
from fastapi.testclient import TestClient

from app_main import app
from src.api.deps import get_current_user
from src.core.config import settings
from src.models.user import User, UserRole
from src.models.user_identity import UserIdentity
from src.services import neon_auth as neon_auth_service


def _ed25519_jwk(kid: str = "neon-test-key"):
    private_key = Ed25519PrivateKey.generate()
    private_pem = private_key.private_bytes(
        encoding=serialization.Encoding.PEM,
        format=serialization.PrivateFormat.PKCS8,
        encryption_algorithm=serialization.NoEncryption(),
    )
    private_jwk = JsonWebKey.import_key(private_pem, {"kid": kid, "use": "sig", "alg": "EdDSA"})
    public_jwk = private_jwk.as_dict(is_private=False)
    public_jwk["kid"] = kid
    public_jwk["alg"] = "EdDSA"
    return private_jwk, {"keys": [public_jwk]}


def _sign_neon_jwt(private_jwk, claims: dict) -> str:
    jwt = JsonWebToken(["EdDSA"])
    header = {"alg": "EdDSA", "typ": "JWT", "kid": private_jwk.kid}
    return jwt.encode(header, claims, private_jwk).decode("utf-8")


def test_neon_exchange_signs_up_and_reuses_user(client: TestClient, db_session, monkeypatch):
    monkeypatch.delitem(app.dependency_overrides, get_current_user, raising=False)
    private_jwk, jwks_payload = _ed25519_jwk()
    base_url = "https://example.neonauth.test/neondb/auth"
    jwks_url = f"{base_url}/.well-known/jwks.json"
    monkeypatch.setattr(settings, "NEON_AUTH_BASE_URL", base_url)
    monkeypatch.setattr(settings, "NEON_AUTH_JWKS_URL", jwks_url)
    monkeypatch.setattr(settings, "DEPLOYMENT_MODE", "single_tenant")
    neon_auth_service.clear_jwks_cache()

    monkeypatch.setattr(
        neon_auth_service.httpx,
        "get",
        lambda url, timeout=5.0: SimpleNamespace(
            raise_for_status=lambda: None,
            json=lambda: jwks_payload,
        ),
    )

    now = int(time.time())
    token = _sign_neon_jwt(
        private_jwk,
        {
            "sub": "neon_user_123",
            "email": "NeonTester@Example.com",
            "name": "Neon Tester",
            "email_verified": False,
            "iss": "https://example.neonauth.test",
            "iat": now,
            "exp": now + 300,
        },
    )

    resp = client.post("/api/auth/neon/exchange", json={"token": token})
    assert resp.status_code == 200, resp.text
    tokens = resp.json()
    assert tokens["access_token"]
    assert tokens["token_type"] == "bearer"

    me = client.get("/api/auth/me", headers={"Authorization": f"Bearer {tokens['access_token']}"})
    assert me.status_code == 200
    assert me.json()["email"] == "neontester@example.com"
    assert me.json()["full_name"] == "Neon Tester"

    user = db_session.query(User).filter(User.email == "neontester@example.com").one()
    assert user.role == UserRole.admin
    ident = db_session.query(UserIdentity).filter(UserIdentity.user_id == user.id).one()
    assert ident.provider == "neon_auth"
    assert ident.provider_subject == "neon_user_123"


def test_neon_exchange_rejects_invalid_token(client: TestClient, monkeypatch):
    private_jwk, jwks_payload = _ed25519_jwk()
    base_url = "https://example.neonauth.test/neondb/auth"
    monkeypatch.setattr(settings, "NEON_AUTH_BASE_URL", base_url)
    monkeypatch.setattr(settings, "NEON_AUTH_JWKS_URL", f"{base_url}/.well-known/jwks.json")
    neon_auth_service.clear_jwks_cache()
    monkeypatch.setattr(
        neon_auth_service.httpx,
        "get",
        lambda url, timeout=5.0: SimpleNamespace(raise_for_status=lambda: None, json=lambda: jwks_payload),
    )

    now = int(time.time())
    wrong_iss_token = _sign_neon_jwt(
        private_jwk,
        {
            "sub": "neon_user_bad",
            "email": "bad@example.com",
            "iss": "https://attacker.example",
            "iat": now,
            "exp": now + 300,
        },
    )
    resp = client.post("/api/auth/neon/exchange", json={"token": wrong_iss_token})
    assert resp.status_code == 401


def test_neon_exchange_assigns_staff_when_admin_already_exists(client: TestClient, db_session, monkeypatch):
    private_jwk, jwks_payload = _ed25519_jwk()
    base_url = "https://example.neonauth.test/neondb/auth"
    monkeypatch.setattr(settings, "NEON_AUTH_BASE_URL", base_url)
    monkeypatch.setattr(settings, "NEON_AUTH_JWKS_URL", f"{base_url}/.well-known/jwks.json")
    monkeypatch.setattr(settings, "DEPLOYMENT_MODE", "single_tenant")
    neon_auth_service.clear_jwks_cache()
    monkeypatch.setattr(
        neon_auth_service.httpx,
        "get",
        lambda url, timeout=5.0: SimpleNamespace(raise_for_status=lambda: None, json=lambda: jwks_payload),
    )

    existing_admin = User(email="owner@example.com", full_name="Owner", role=UserRole.admin, is_active=True)
    db_session.add(existing_admin)
    db_session.commit()

    now = int(time.time())
    second_token = _sign_neon_jwt(
        private_jwk,
        {
            "sub": "neon_user_second",
            "email": "second@example.com",
            "name": "Second User",
            "email_verified": False,
            "iss": "https://example.neonauth.test",
            "iat": now,
            "exp": now + 300,
        },
    )
    resp = client.post("/api/auth/neon/exchange", json={"token": second_token})
    assert resp.status_code == 200, resp.text
    assert resp.headers.get("cache-control") == "no-store"
    second_user = db_session.query(User).filter(User.email == "second@example.com").one()
    assert second_user.role == UserRole.staff

