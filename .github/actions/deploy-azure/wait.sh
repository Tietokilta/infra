#!/usr/bin/env bash
# Environment: URL, HEADER (empty for health-only), EXPECTED, CONSECUTIVE, INTERVAL, TIMEOUT.
set -uo pipefail
# Bash evaluates arithmetic operands as expressions, so allow digits only
for v in CONSECUTIVE INTERVAL TIMEOUT; do
  if ! [[ ${!v} =~ ^[1-9][0-9]*$ ]]; then
    echo "::error::$v must be a positive whole number, got '${!v}'"
    exit 1
  fi
done
format='%{http_code}'
if [[ -n ${HEADER:-} ]]; then
  want=$EXPECTED
  format+=" %header{$HEADER}"
else
  want=healthy
fi
end=$((SECONDS + TIMEOUT))
n=0
last="no response"
while ((SECONDS < end)); do
  # A new curl per request, so App Service's affinity cookie cannot pin one instance
  out=$(curl -sS --max-time 10 -H 'Cache-Control: no-cache' -o /dev/null -w "$format" "$URL") || out=000
  code=${out%% *}
  got=
  if [[ $code == 2?? ]]; then
    if [[ -n ${HEADER:-} ]]; then
      got=${out#"$code"}
      got=${got# }
    else
      got=healthy
    fi
    last=${got:-"no $HEADER header (HTTP $code)"}
  else
    last="HTTP $code"
  fi
  if [[ -n $got && $got == "$want" ]]; then
    if ((++n >= CONSECUTIVE)); then
      echo "serving $got ($n/$CONSECUTIVE)"
      exit 0
    fi
  else
    n=0
  fi
  echo "got '$last' ($n/$CONSECUTIVE)"
  sleep "$INTERVAL"
done
echo "::error::$URL did not serve ${HEADER:+$HEADER }'$want' $CONSECUTIVE times in a row within ${TIMEOUT}s. Last: '$last'"
exit 1
