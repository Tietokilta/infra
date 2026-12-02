#!/usr/bin/env bash
# Polls URL until its HEADER response header equals EXPECTED in CONSECUTIVE
# responses in a row. Without HEADER (health-only), any non-error response
# counts. Any miss resets the count. Gives up after TIMEOUT seconds.
# Environment: URL, HEADER, EXPECTED, CONSECUTIVE, INTERVAL, TIMEOUT.
set -uo pipefail
if [[ -n ${HEADER:-} ]]; then want=$EXPECTED; else want=healthy; fi
end=$((SECONDS + TIMEOUT))
n=0
got=
while ((SECONDS < end)); do
  # A new curl per request: no connection reuse or cookies, so App Service's
  # affinity cookie cannot pin it to one instance. Redirects are not followed.
  if [[ -n ${HEADER:-} ]]; then
    got=$(curl -fsS --max-time 10 -H 'Cache-Control: no-cache' -o /dev/null -w "%header{$HEADER}" "$URL") || got=
  elif curl -fsS --max-time 10 -H 'Cache-Control: no-cache' -o /dev/null "$URL"; then
    got=healthy
  else
    got=
  fi
  if [[ -n $got && $got == "$want" ]]; then
    if ((++n >= CONSECUTIVE)); then
      echo "serving $got ($n/$CONSECUTIVE)"
      exit 0
    fi
  else
    n=0
  fi
  echo "got '${got:-error}' ($n/$CONSECUTIVE)"
  sleep "$INTERVAL"
done
echo "::error::$URL did not serve ${HEADER:+$HEADER }'$want' $CONSECUTIVE times in a row within ${TIMEOUT}s. Last: '${got:-error}'"
exit 1
