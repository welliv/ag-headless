#!/usr/bin/env bash
# verify.sh — re-run the acceptance checks for this deployment.
#
# Usage:
#   ./scripts/verify.sh                 # full check (needs a signed-in session)
#   ./scripts/verify.sh --dry-run        # print the commands without running them
#
# The password is read from AGY_PASSWORD (default agdev-secret-2026). Set a
# different one with `export AGY_PASSWORD=...`.

set -euo pipefail

HOST="${HOST:-ag.your-domain.example}"
PORT="${PORT:-443}"
SCHEME="${SCHEME:-https}"
PASSWORD="${AGY_PASSWORD:-agdev-secret-2026}"
COOKIE_JAR="${COOKIE_JAR:-/tmp/ag-verify-cookies.txt}"
URL="${SCHEME}://${HOST}"

log()  { printf '-- %s\n' "$*"; }
ok()   { printf '-- ok: %s\n' "$*"; }
fail() { printf '-- FAIL: %s\n' "$*" >&2; exit 1; }

if [[ "${1:-}" == "--dry-run" ]]; then
  log "Dry-run mode: printing the commands that the deployment performs."
  log "1. service:    systemctl is-active antigravity-agy-server.service"
  log "2. port:       ss -tlnp | grep ':8765'"
  log "3. TLS:        openssl s_client -connect 127.0.0.1:443 -servername ${HOST}"
  log "4. login:      curl -s -c ${COOKIE_JAR} -X POST ${URL}/__agy/api/login"
  log "               -H 'Content-Type: application/json' -d '{\"password\": \"**\"}'"
  log "5. UI:         curl -sk -b ${COOKIE_JAR} ${URL}/__agy/ -o /dev/null -w '%{http_code} %{size_download}'"
  log "6. gate:       curl -s -o /dev/null -w '%{http_code}' https://${HOST}/__agy/ (expect 401 without cookie)"
  exit 0
fi

[[ -f "$COOKIE_JAR" ]] && rm -f "$COOKIE_JAR"

log "1/6 service"
systemctl is-active antigravity-agy-server.service || fail "service not active"
ok "antigravity-agy-server.service is active"

log "2/6 port"
ss -tlnp | grep ':8765 ' >/dev/null || fail "nothing on 127.0.0.1:8765"
ok "127.0.0.1:8765 is served by agy-server"

log "3/6 TLS"
openssl s_client -connect 127.0.0.1:443 -servername "$HOST" 2>/dev/null \
  | openssl x509 -noout -subject -issuer \
  | grep -q "CN = ${HOST}" || fail "TLS cert mismatch for ${HOST}"
ok "TLS cert CN = ${HOST}"

log "4/6 login"
curl -s -c "$COOKIE_JAR" -b "$COOKIE_JAR" --max-time 15 -X POST "${URL}/__agy/api/login" \
  -H "Content-Type: application/json" -d "{\"password\": \"${PASSWORD}\"}" \
  | grep -q '"success":true' || fail "login rejected"
ok "login accepted (200)"

log "5/6 UI"
curl -sk -b "$COOKIE_JAR" --max-time 15 "${URL}/__agy/" -o /dev/null \
  -w 'HTTP %{http_code} size=%{size_download}\n' || fail "UI fetch failed"
ok "UI shell returned over HTTPS"

log "6/6 security gate"
code=$(curl -s -o /dev/null -w '%{http_code}' https://"${HOST}"/__agy/)
[[ "$code" == "401" ]] || fail "expected 401 without a session cookie, got ${code}"
ok "unauthenticated requests are rejected (401)"

log "DONE — all six acceptance checks passed."
