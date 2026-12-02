#!/usr/bin/env bash
# Runs deploy-azure/wait.sh against a scripted local HTTP server
# (wait-server.py) and checks its exit status, output and duration.
set -euo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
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
# check NAME EXIT MAX_SECONDS EXPECTED_OUTPUT [VAR=value...]
# Runs wait.sh with the defaults below, overridden by the VAR=value arguments.
check() {
  local name=$1 want_exit=$2 max=$3 want_out=$4
  shift 4
  local start=$SECONDS rc=0
  env -i PATH="$PATH" HEADER=x-git-commit-sha EXPECTED=new CONSECUTIVE=3 INTERVAL=1 TIMEOUT=8 "$@" \
    bash "$here/../deploy-azure/wait.sh" >"$work/out" 2>&1 || rc=$?
  local took=$((SECONDS - start)) problem=""
  if [ "$rc" -ne "$want_exit" ]; then problem="exit $rc, expected $want_exit"; fi
  if [ "$took" -gt "$max" ]; then problem="$problem; took ${took}s, expected at most ${max}s"; fi
  if ! grep -qF -- "$want_out" "$work/out"; then problem="$problem; output lacks '$want_out'"; fi
  if [ -n "$problem" ]; then
    echo "::error::FAIL $name: ${problem#; }"
    sed 's/^/    /' "$work/out"
    failures=$((failures + 1))
  else
    echo "ok   $name (${took}s)"
  fi
}

check "header match" 0 4 "serving new (3/3)" URL="$base/seq/new"
check "wrong version" 1 5 "Last: 'old'" URL="$base/seq/old" TIMEOUT=3
check "flapping, then 3 good" 0 14 "got 'old' (0/3)" URL="$base/seq/new,new,old,new,old,new,new,new" TIMEOUT=15
check "5xx" 1 5 "Last: 'HTTP 500'" URL="$base/seq/500" TIMEOUT=3
check "unreachable" 1 5 "Failed to connect" URL="http://127.0.0.1:$closed/" TIMEOUT=3
check "timeout" 1 3 "within 1s" URL="$base/seq/old" TIMEOUT=1 INTERVAL=1
check "health-only pass" 0 6 "serving healthy (3/3)" URL="$base/seq/500,new" HEADER=
check "health-only fail" 1 5 "Last: 'HTTP 500'" URL="$base/seq/500" HEADER= TIMEOUT=3
check "redirect with the header" 1 5 "Last: 'HTTP 302'" URL="$base/redirect/new" TIMEOUT=3
check "health-only redirect" 1 5 "Last: 'HTTP 302'" URL="$base/redirect/new" HEADER= TIMEOUT=3
# A non-2xx answer never matches, even when expected equals its log text
check "redirect matching the log text" 1 5 "Last: 'HTTP 302'" URL="$base/redirect/new" EXPECTED="HTTP 302" CONSECUTIVE=2 TIMEOUT=3
check "error matching the log text" 1 5 "Last: 'HTTP 500'" URL="$base/seq/500" EXPECTED="HTTP 500" CONSECUTIVE=2 TIMEOUT=3
# Numeric inputs are used in Bash arithmetic, which would run this payload
check "arithmetic payload rejected" 1 1 "TIMEOUT must be a positive whole number" \
  URL="$base/seq/new" TIMEOUT="BASH_VERSINFO[\$(touch $work/payload-ran)0]"
if [ -e "$work/payload-ran" ]; then
  echo "::error::FAIL arithmetic payload rejected: the payload ran"
  failures=$((failures + 1))
fi
check "non-numeric consecutive rejected" 1 1 "CONSECUTIVE must be a positive whole number" \
  URL="$base/seq/new" CONSECUTIVE=3x

if [ "$failures" -gt 0 ]; then
  echo "$failures case(s) failed"
  exit 1
fi
echo "All cases passed"
