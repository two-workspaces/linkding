# linkding from upstream's own image (Debian slim, Python 3.13, uWSGI), pinned. Bump the
# tag to upgrade: migrations run on every boot.
# The plain variant on purpose, not -plus: -plus adds Chromium and Node.js for HTML
# snapshots, and every snapshot starts a headless Chromium that doesn't fit the 0.5 GB
# of Railway's Free plan.
FROM sissbruecker/linkding:1.47.0

# 1. custom.py: upstream's hook for extra Django settings (imported last by the
#    production settings). Ours trusts Railway's X-Forwarded-Proto, so Django knows the
#    site is https: the CSRF origin check passes on any domain and cookies are Secure.
# 2. The entrypoint checks memory and the first-boot admin, then runs upstream's
#    bootstrap.sh; notice.py answers with a page that says what to fix instead of a
#    crash loop.
COPY railway/custom.py /etc/linkding/bookmarks/settings/custom.py
COPY --chmod=0755 railway/railway-entrypoint.sh /usr/local/bin/railway-entrypoint.sh
COPY railway/notice.py /usr/local/share/railway/notice.py

# uWSGI logs the visitor from X-Forwarded-For (Railway puts the visitor first) instead
# of Railway's edge address.
ENV LD_LOG_X_FORWARDED_FOR=true
# uWSGI's HTTP router closes the connection after every response without saying so,
# and Railway's edge, which reuses connections, now and then sent a request down one
# just as it closed: HTTP 502 "proxy closed idle connection" (2 in 400 API writes).
# Saying "Connection: close" on every response stops the reuse.
ENV UWSGI_ROUTE_RUN="addheader:Connection: close"

WORKDIR /etc/linkding
CMD ["/usr/local/bin/railway-entrypoint.sh"]
