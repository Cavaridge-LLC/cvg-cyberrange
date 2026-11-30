#!/usr/bin/env bash
# Usage: wait-for-port.sh HOST PORT [TIMEOUT_SECONDS] [HINT]
set -euo pipefail
host="$1"; port="$2"; timeout="${3:-1800}"; hint="${4:-}"
deadline=$((SECONDS + timeout))
printf 'Waiting for %s:%s ' "$host" "$port"
until (exec 3<>"/dev/tcp/$host/$port") 2>/dev/null; do
  if (( SECONDS >= deadline )); then
    echo; echo "Timed out waiting for $host:$port. $hint" >&2; exit 1
  fi
  printf '.'; sleep 10
done
echo " up"
