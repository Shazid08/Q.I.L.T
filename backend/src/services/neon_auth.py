"""Verify Neon Managed Better Auth JWTs against the branch JWKS endpoint."""

from __future__ import annotations

import logging
import threading
from urllib.parse import urlparse

import httpx
from authlib.jose import JsonWebKey, JsonWebToken, KeySet
from authlib.jose.errors import JoseError

from src.core.config import settings

logger = logging.getLogger(__name__)

_ALLOWED_ALGORITHMS = ["EdDSA", "ES256", "RS256"]
_jwt = JsonWebToken(_ALLOWED_ALGORITHMS)
_jwks_lock = threading.Lock()
_cached_jwks: tuple[str, KeySet] | None = None


class NeonAuthVerificationError(Exception):
    """Raised when a Neon Auth token is missing, malformed, or fails validation."""


def clear_jwks_cache() -> None:
    """Test hook: drop cached JWKS so mocked keys take effect cleanly."""
    global _cached_jwks
    with _jwks_lock:
        _cached_jwks = None


def _fetch_jwks(jwks_url: str) -> KeySet:
    response = httpx.get(jwks_url, timeout=5.0)
    response.raise_for_status()
    return JsonWebKey.import_key_set(response.json())


def _get_jwks(jwks_url: str, *, force_refresh: bool = False) -> KeySet:
    global _cached_jwks
    with _jwks_lock:
        if not force_refresh and _cached_jwks is not None and _cached_jwks[0] == jwks_url:
            return _cached_jwks[1]
    key_set = _fetch_jwks(jwks_url)
    with _jwks_lock:
        _cached_jwks = (jwks_url, key_set)
    return key_set


def _issuer_matches(issuer: object, base_url: str) -> bool:
    if not isinstance(issuer, str) or not issuer.strip():
        return False
    normalized_iss = issuer.strip().rstrip("/")
    normalized_base = base_url.strip().rstrip("/")
    parsed_base = urlparse(normalized_base)
    base_origin = f"{parsed_base.scheme}://{parsed_base.netloc}".rstrip("/")
    return normalized_iss in {normalized_base, base_origin}


def verify_neon_jwt(token: str) -> dict:
    """Decode and verify a Neon Managed Better Auth JWT, returning its claims."""
    if not settings.NEON_AUTH_BASE_URL or not settings.NEON_AUTH_JWKS_URL:
        raise NeonAuthVerificationError("Neon Auth is not configured.")

    last_exc: Exception | None = None
    for force_refresh in (False, True):
        try:
            key_set = _get_jwks(settings.NEON_AUTH_JWKS_URL, force_refresh=force_refresh)
            claims = _jwt.decode(token, key_set)
            claims.validate()
            data = dict(claims)
            if not _issuer_matches(data.get("iss"), settings.NEON_AUTH_BASE_URL):
                raise NeonAuthVerificationError("Unexpected token issuer.")
            return data
        except (httpx.HTTPError, JoseError, ValueError, TypeError) as exc:
            last_exc = exc
            if force_refresh:
                break

    logger.warning("Failed to verify Neon Auth JWT: %s", type(last_exc).__name__ if last_exc else "unknown")
    raise NeonAuthVerificationError("Invalid or expired Neon Auth session.") from last_exc
