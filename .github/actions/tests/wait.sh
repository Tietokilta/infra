#!/usr/bin/env bash
# Runs deploy-azure/wait.sh against a scripted local HTTP server
# (wait-server.py) and checks its exit status, output and timing.
set -euo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
wait_sh="$here/../deploy-azure/wait.sh"
work=$(mktemp -d)
python3 "$here/wait-server.py" "$work/port" &
server=$!
trap 'kill "$server"; rm -rf "$work"' EXIT
for _ in $(seq 50); do
  if [ -s "$work/port" ]; then break; fi
  sleep 0.1
done
base="http://127.0.0.1:$(cat "$work/port")"
# A port nothing listens on
closed=$(python3 -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')

failures=0
# check NAME EXIT MAX_SECONDS EXPECTED_OUTPUT [VAR=value...] [-- ARGS...]
# Runs wait.sh with defaults INTERVAL=1 TIMEOUT=8 CONSECUTIVE=3, overridden by
# the VAR=value arguments, and checks the exit status, that it finished
# within MAX_SECONDS, and that its output (with $GITHUB_OUTPUT appended)
# contains EXPECTED_OUTPUT.
check() {
  local name=$1 want_exit=$2 max=$3 want_out=$4
  shift 4
  local vars=() args=()
  while [ $# -gt 0 ]; do
    if [ "$1" = -- ]; then
      shift
      args=("$@")
      break
    fi
    vars+=("$1")
    shift
  done
  : >"$work/github_output"
  local start=$SECONDS rc=0
  env -i PATH="$PATH" GITHUB_OUTPUT="$work/github_output" \
    INTERVAL=1 TIMEOUT=8 CONSECUTIVE=3 "${vars[@]}" \
    bash "$wait_sh" "${args[@]}" >"$work/out" 2>&1 || rc=$?
  local took=$((SECONDS - start))
  cat "$work/github_output" >>"$work/out"
  local problem=""
  if [ "$rc" -ne "$want_exit" ]; then problem="exit $rc, expected $want_exit"; fi
  if [ "$took" -gt "$max" ]; then problem="$problem; took ${took}s, expected at most ${max}s"; fi
  if [ -n "$want_out" ] && ! grep -qF -- "$want_out" "$work/out"; then problem="$problem; output lacks '$want_out'"; fi
  if [ -n "$problem" ]; then
    echo "::error::FAIL $name: ${problem#; }"
    sed 's/^/    /' "$work/out"
    failures=$((failures + 1))
  else
    echo "ok   $name (${took}s)"
  fi
}

sha=0123456789abcdef0123456789abcdef01234567
regex='^App [^[:space:]]+ ([0-9a-f]{40})$'

# Matches
check "header match, header name in another case" 0 5 "served=abc" \
  URL="$base/seq/abc" HEADER=x-app-version EXPECTED=abc
check "body regex match" 0 5 "served=$sha" \
  URL="$base/seq/$sha" BODY_REGEX="$regex" EXPECTED="$sha"
check "old version, then the new one" 0 7 "serving new (3/3)" \
  URL="$base/seq/old,old,new" HEADER=X-App-Version EXPECTED=new
check "sends Cache-Control: no-cache" 0 5 "served=abc" \
  URL="$base/no-cache/abc" HEADER=X-App-Version EXPECTED=abc
check "consecutive 1" 0 2 "(1/1)" \
  URL="$base/seq/abc" HEADER=X-App-Version EXPECTED=abc CONSECUTIVE=1

# Misses reset the count
check "a miss resets the count" 0 7 "count reset after 1 match(es)" \
  URL="$base/seq/new,old,new,new,new" HEADER=X-App-Version EXPECTED=new
check "an error status resets the count" 0 7 "count reset after 2 match(es)" \
  URL="$base/seq/new,new,500,new,new,new" HEADER=X-App-Version EXPECTED=new
check "flapping never reaches 3 in a row" 1 10 "count reset after 2 match(es)" \
  URL="$base/seq/new,new,old,new,new,old,new,new,old,new,new,old" HEADER=X-App-Version EXPECTED=new

# Failures report the last observation
check "wrong version" 1 6 "Last: serving old" \
  URL="$base/seq/old" HEADER=X-App-Version EXPECTED=new TIMEOUT=4
check "body regex with wrong version" 1 6 "Last: serving $sha" \
  URL="$base/seq/$sha" BODY_REGEX="$regex" EXPECTED=fedcba TIMEOUT=4
check "body does not match the regex" 1 6 "Last: body does not match body-regex" \
  URL="$base/seq/none" BODY_REGEX="$regex" EXPECTED="$sha" TIMEOUT=4
check "missing header" 1 6 "Last: no X-App-Version header (HTTP 200)" \
  URL="$base/seq/none" HEADER=X-App-Version EXPECTED=abc TIMEOUT=4
check "redirects are not followed" 1 6 "Last: HTTP 302" \
  URL="$base/redirect/abc" HEADER=X-App-Version EXPECTED=abc TIMEOUT=4
check "unreachable" 1 6 "Last: curl exit 7" \
  URL="http://127.0.0.1:$closed/" HEADER=X-App-Version EXPECTED=abc TIMEOUT=4

# Health-only mode
check "health-only counts any 2xx" 0 7 "served=200" \
  URL="$base/seq/500,none,none,none"
check "health-only with an error status" 1 6 "Last: HTTP 500" \
  URL="$base/seq/500" TIMEOUT=4

# The deadline caps both requests and pauses
check "deadline cuts a hanging request" 1 5 "Last: curl exit 28" \
  URL="$base/slow/30/abc" HEADER=X-App-Version EXPECTED=abc TIMEOUT=3
check "deadline cuts the pause" 1 4 "within 2s" \
  URL="$base/seq/old" HEADER=X-App-Version EXPECTED=new TIMEOUT=2 INTERVAL=60

# Input validation
check "validate accepts good inputs" 0 1 "" \
  URL="$base/seq/abc" HEADER=X-App-Version EXPECTED=abc -- --validate
check "header and body-regex together" 1 1 "not both" \
  URL="$base/seq/abc" HEADER=X-App-Version BODY_REGEX="$regex" EXPECTED=abc
check "invalid regex" 1 1 "not a valid extended regex" \
  URL="$base/seq/abc" BODY_REGEX='([' EXPECTED=abc
check "interval 0" 1 1 "INTERVAL must be a positive whole number" \
  URL="$base/seq/abc" INTERVAL=0
check "non-numeric timeout" 1 1 "TIMEOUT must be a positive whole number" \
  URL="$base/seq/abc" TIMEOUT=10s
check "empty expected" 1 1 "expected is empty" \
  URL="$base/seq/abc" HEADER=X-App-Version EXPECTED=
check "empty URL" 1 1 "URL is empty" \
  URL=

if [ "$failures" -gt 0 ]; then
  echo "$failures case(s) failed"
  exit 1
fi
echo "All cases passed"
