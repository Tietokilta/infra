#!/usr/bin/env bash
# Waits until URL serves EXPECTED in CONSECUTIVE responses in a row, or, when
# neither HEADER nor BODY_REGEX is set, until it answers with a 2xx status
# CONSECUTIVE times in a row.
#
# Environment:
#   URL           URL to poll. Redirects are not followed.
#   HEADER        Response header that reports the version; name compared
#                 case-insensitively, value trimmed.
#   BODY_REGEX    Extended regex with one capture group, matched against the
#                 whole body (trailing newlines removed); group 1 is the version.
#   EXPECTED      Version to wait for.
#   CONSECUTIVE   Matches needed in a row; any miss resets the count.
#   INTERVAL      Seconds between requests.
#   TIMEOUT       Seconds before giving up. Caps request time and pauses too.
#
# With --validate, only checks the inputs.
#
# Writes the last observed version (or HTTP status in health-only mode) to
# `served` in $GITHUB_OUTPUT when that is set.
set -euo pipefail

fail() {
  echo "::error::$1"
  exit 1
}

for name in CONSECUTIVE INTERVAL TIMEOUT; do
  if ! [[ "${!name}" =~ ^[1-9][0-9]{0,5}$ ]]; then
    fail "$name must be a positive whole number, got '${!name}'"
  fi
done
if [ -z "${URL:-}" ]; then fail "URL is empty"; fi
HEADER=${HEADER:-}
BODY_REGEX=${BODY_REGEX:-}
if [ -n "$HEADER" ] && [ -n "$BODY_REGEX" ]; then
  fail "Set header or body-regex, not both"
fi
if [ -n "$BODY_REGEX" ]; then
  # Exit status 2 means the regex itself is invalid
  set +e
  [[ "" =~ $BODY_REGEX ]]
  rc=$?
  set -e
  if [ "$rc" -eq 2 ]; then fail "body-regex is not a valid extended regex: $BODY_REGEX"; fi
fi
if [ -z "${EXPECTED:-}" ] && { [ -n "$HEADER" ] || [ -n "$BODY_REGEX" ]; }; then
  fail "expected is empty"
fi
if [ "${1:-}" = --validate ]; then exit 0; fi

if [ -n "$HEADER" ]; then
  what="header $HEADER '$EXPECTED'"
elif [ -n "$BODY_REGEX" ]; then
  what="body version '$EXPECTED'"
else
  what="a 2xx status"
fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
header_lc=$(tr '[:upper:]' '[:lower:]' <<<"$HEADER")
matches=0
last="no response"
served=""

now_ms() {
  local t=${EPOCHREALTIME//[!0-9]/}
  echo $((10#$t / 1000))
}
deadline=$(($(now_ms) + TIMEOUT * 1000))
# Seconds left before the deadline, at most $1, formatted for curl and sleep.
# 0.000 once the deadline has passed.
budget() {
  local left=$((deadline - $(now_ms)))
  if [ "$left" -gt $(($1 * 1000)) ]; then left=$(($1 * 1000)); fi
  if [ "$left" -lt 0 ]; then left=0; fi
  printf '%d.%03d' $((left / 1000)) $((left % 1000))
}

write_output() {
  # One line, so a body capture cannot add other outputs
  if [ -n "${GITHUB_OUTPUT:-}" ]; then echo "served=${served//[$'\r\n']/ }" >>"$GITHUB_OUTPUT"; fi
}

echo "Waiting up to ${TIMEOUT}s for $URL to report $what in $CONSECUTIVE consecutive responses"
while true; do
  request_timeout=$(budget 10)
  if [ "$request_timeout" = 0.000 ]; then break; fi
  # A new curl per request: no connection reuse and no cookies, so App
  # Service's instance affinity cookie never pins the request to one instance.
  # Without --location, the status and headers belong to this URL's own
  # response. curl fails on a truncated body, so a 2xx here is complete.
  rc=0
  status=$(curl --silent --show-error --max-time "$request_timeout" \
    --header 'Cache-Control: no-cache' \
    --dump-header "$work/headers" --output "$work/body" --write-out '%{http_code}' \
    "$URL" 2>"$work/err") || rc=$?
  match=false
  if [ "$rc" -ne 0 ]; then
    last="curl exit $rc: $(head -c 300 "$work/err")"
  elif [[ ! "$status" =~ ^2[0-9][0-9]$ ]]; then
    last="HTTP $status"
  elif [ -n "$header_lc" ]; then
    served=$(tr -d '\r' <"$work/headers" | awk -v h="$header_lc" '{
      i = index($0, ":")
      if (i > 1 && tolower(substr($0, 1, i - 1)) == h) {
        v = substr($0, i + 1)
        gsub(/^[ \t]+|[ \t]+$/, "", v)
        print v
        exit
      }
    }')
    if [ -z "$served" ]; then
      last="no $HEADER header (HTTP $status)"
    else
      last="serving $served"
      if [ "$served" = "$EXPECTED" ]; then match=true; fi
    fi
  elif [ -n "$BODY_REGEX" ]; then
    body=$(tr -d '\0' <"$work/body")
    if [[ "$body" =~ $BODY_REGEX ]]; then
      served=${BASH_REMATCH[1]-}
      last="serving $served"
      if [ "$served" = "$EXPECTED" ]; then match=true; fi
    else
      last="body does not match body-regex (HTTP $status, body starts: $(head -c 100 <<<"$body" | tr '\n' ' '))"
    fi
  else
    served=$status
    last="HTTP $status"
    match=true
  fi
  # A response that completes after the deadline does not count
  if [ "$(now_ms)" -ge "$deadline" ]; then
    last="$last (completed after the deadline)"
    break
  fi
  if [ "$match" = true ]; then
    matches=$((matches + 1))
    echo "$last ($matches/$CONSECUTIVE)"
    if [ "$matches" -ge "$CONSECUTIVE" ]; then
      write_output
      exit 0
    fi
  else
    if [ "$matches" -gt 0 ]; then echo "count reset after $matches match(es)"; fi
    matches=0
    echo "$last"
  fi
  pause=$(budget "$INTERVAL")
  if [ "$pause" = 0.000 ]; then break; fi
  sleep "$pause"
done
write_output
fail "$URL did not report $what in $CONSECUTIVE consecutive responses within ${TIMEOUT}s. Last: $last"
