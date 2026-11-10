"""Validation helpers for administrative Supabase endpoints."""

from __future__ import annotations

from urllib.parse import urlsplit


_PROJECT_HOST = "kekcfxoiyufskltnzlie.supabase.co"


def validate_supabase_url(value: str) -> str:
    """Return a canonical Supabase project URL or reject unsafe destinations."""
    parsed = urlsplit(value.strip())
    host = parsed.hostname or ""
    if (
        parsed.scheme.lower() != "https"
        or host.lower() != _PROJECT_HOST
        or parsed.username is not None
        or parsed.password is not None
        or parsed.port is not None
        or parsed.path not in ("", "/")
        or parsed.query
        or parsed.fragment
    ):
        raise ValueError(
            "SUPABASE_URL precisa corresponder ao projeto EcoScan configurado."
        )
    return f"https://{host.lower()}"
