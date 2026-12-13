# Railway: TLS ends at Railway's edge, which forwards plain http with
# X-Forwarded-Proto: https. Trusting that header lets Django see https requests, so the
# CSRF origin check (Origin must match the request's scheme and host) passes on the
# Railway domain and on a custom domain alike, with no LD_CSRF_TRUSTED_ORIGINS needed,
# and the session and CSRF cookies are sent with the Secure flag.
# Railway's healthcheck comes without the header and gets plain http, which is fine:
# nothing here redirects.
import os as _os

SECURE_PROXY_SSL_HEADER = ("HTTP_X_FORWARDED_PROTO", "https")

if _os.getenv("LD_SECURE_COOKIES", "true").lower() in ("1", "true", "yes"):
    SESSION_COOKIE_SECURE = True
    CSRF_COOKIE_SECURE = True

# SQLite under concurrent writes: Django's default deferred transactions can't wait for
# a lock once they have read, so parallel saves (the browser extension, an API script
# and the background tasks at once) failed with "database is locked" on Railway (8 API
# writers: 180 of 400 got HTTP 500). Taking the write lock at the start of each
# transaction lets SQLite's busy timeout queue them instead. Postgres is left alone.
from .base import DATABASES as _DATABASES

if _DATABASES["default"]["ENGINE"] == "django.db.backends.sqlite3":
    _opts = _DATABASES["default"].setdefault("OPTIONS", {})
    _opts.setdefault("timeout", 20)
    _opts.setdefault("transaction_mode", "IMMEDIATE")
