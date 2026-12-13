#!/bin/bash
# Railway entrypoint for linkding. Maps $PORT, checks memory and the first-boot admin,
# then runs upstream's ./bootstrap.sh unchanged (secret key, migrations, initial
# superuser, background tasks, uWSGI). Anything that would stop it at startup shows a
# notice page on $PORT instead, so the deploy doesn't restart in a loop.
set -u
cd /etc/linkding || exit 1

DATA=/etc/linkding/data
NOTICE=/usr/local/share/railway/notice.py
export LD_SERVER_PORT="${PORT:-9090}"
MIN_MEMORY_MB="${RAILWAY_MIN_MEMORY_MB:-200}"
MIN_PASSWORD=12

notice() { # notice TITLE BODY
  echo "railway: $1" >&2
  printf '%s\n' "$2" | sed 's/^/railway:   /' >&2
  exec python3 "$NOTICE" "$LD_SERVER_PORT" "$1" "$2"
}

is_true() { case "${1:-}" in 1|true|True|TRUE|yes) return 0 ;; *) return 1 ;; esac; }

# --- memory: below the floor, uWSGI workers and the task runner get killed mid-request
limit=$(cat /sys/fs/cgroup/memory.max 2>/dev/null || echo max)
if [ "$limit" != "max" ] && [ "$limit" -lt $((MIN_MEMORY_MB * 1024 * 1024)) ] 2>/dev/null; then
  notice "not enough memory" "This service has $((limit / 1024 / 1024)) MB of memory; linkding needs at least ${MIN_MEMORY_MB} MB.
Raise the memory limit in the service's settings (or remove it), then redeploy."
fi

# --- volume: without one, bookmarks vanish at the next deploy
if ! grep -q " $DATA " /proc/mounts; then
  echo "railway: WARNING: no volume is mounted at $DATA, so bookmarks are lost at the next deploy. Add a volume at $DATA." >&2
fi
mkdir -p "$DATA"
if ! touch "$DATA/.railway-write-test" 2>/dev/null; then
  notice "the data volume is not writable" "linkding could not write to $DATA, where it keeps its database.
Check the volume attached to this service."
fi
rm -f "$DATA/.railway-write-test"

# --- settings: a variable linkding can't parse (LD_DB_OPTIONS that isn't JSON, a bad
# number) makes every manage.py step fail while uWSGI still starts and answers 500s, so
# the healthcheck fails and the deploy restarts. Load the settings once first.
if ! out=$(DJANGO_SETTINGS_MODULE=bookmarks.settings.prod python3 manage.py check 2>&1); then
  printf '%s\n' "$out" >&2
  notice "its settings don't load" "$(printf '%s\n' "$out" | grep -v -e '^ ' -e '^Traceback' -e '^During handling' -e '^$' | tail -n 2)
One of the service's variables has a value linkding can't use: check any LD_ or OIDC_ variable you added or changed."
fi

# --- first boot: an account must exist that can sign in, and no stranger may claim it.
# Upstream creates LD_SUPERUSER_NAME with LD_SUPERUSER_PASSWORD, or with no usable
# password when the password is empty (meant for proxy sign-in), which would leave a
# fresh install with nobody able to log in. So on a database without users, require
# both, unless sign-in comes from OIDC or an auth proxy.
users=$(python3 - "$DATA/db.sqlite3" <<'PY' 2>/dev/null
import os, sqlite3, sys
p = sys.argv[1]
if not os.path.exists(p):
    print(0); raise SystemExit
try:
    c = sqlite3.connect(f"file:{p}?mode=ro", uri=True)
    print(c.execute("select count(*) from auth_user").fetchone()[0])
except Exception:
    print(0)
PY
)
users=${users:-0}
if [ "$users" = "0" ] && ! is_true "${LD_ENABLE_OIDC:-}" && ! is_true "${LD_ENABLE_AUTH_PROXY:-}"; then
  name="${LD_SUPERUSER_NAME:-}"
  pass="${LD_SUPERUSER_PASSWORD:-}"
  if [ -z "$name" ]; then
    notice "no admin account set" "LD_SUPERUSER_NAME is empty, and this database has no accounts yet, so nobody could sign in.
Set LD_SUPERUSER_NAME (for example admin) and LD_SUPERUSER_PASSWORD (at least $MIN_PASSWORD characters), then redeploy."
  fi
  if [ "${#pass}" -lt "$MIN_PASSWORD" ]; then
    notice "the admin password is too short" "LD_SUPERUSER_PASSWORD has ${#pass} characters; the first admin account needs at least $MIN_PASSWORD.
Nothing was created. Set a longer password (or restore the generated one), then redeploy."
  fi
  echo "railway: first boot: creating the admin account '$name' from LD_SUPERUSER_NAME / LD_SUPERUSER_PASSWORD" >&2
fi

# --- run upstream's bootstrap.sh; it ends by exec'ing uWSGI in the foreground
stop() {
  [ -n "${app:-}" ] && kill -TERM "$app" 2>/dev/null
  sv=$(cat /etc/linkding/supervisord.pid 2>/dev/null) && [ -n "$sv" ] && kill -TERM "$sv" 2>/dev/null
  wait "${app:-}" 2>/dev/null
  exit 0
}
trap stop TERM INT

started=$(date +%s)
./bootstrap.sh &
app=$!
wait "$app"
rc=$?
ran=$(( $(date +%s) - started ))
if [ "$ran" -lt 120 ]; then
  notice "it stopped during startup" "linkding exited with code $rc after $ran seconds, before it was up.
The deploy logs just above this page's start say why (a failed database migration, a full volume, a bad option)."
fi
echo "railway: linkding exited with code $rc after $ran seconds; Railway restarts the service" >&2
exit "$rc"
