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
