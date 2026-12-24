#!/usr/bin/env bash
# Checks Zinc against Node and curl, in both directions.
#
#     checks/http.sh VM IMAGE

set -euo pipefail
vm=$1
image=$2
if command -v cygpath > /dev/null; then image=$(cygpath -w "$image"); fi
checks=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
node=8081
pharo=8082

evaluate() {
  "$vm" --headless "$image" --no-default-preferences eval "$1"
}

# Job control gives each server a process group of its own, so that the end also reaches
# the machine behind a script that starts it.
set -m
node "$checks/http.mjs" server $node &
servers=("$!")
evaluate "BrotliHttpCheck new serveOn: $pharo for: 5 minutes" &
servers+=("$!")
set +m
trap 'for server in "${servers[@]}"; do kill -- "-$server" 2> /dev/null || true; done' EXIT
for address in "$node/1" "$pharo/1"; do
  curl --silent --output /dev/null --retry 60 --retry-delay 1 --retry-all-errors --max-time 90 "http://localhost:$address"
done

report=$(evaluate "BrotliHttpCheck new getFrom: 'http://localhost:$node'")
echo "A client in Pharo and a server in Node: $report"
if grep -q BAD <<< "$report" || ! grep -q 'ok 200000/parts' <<< "$report"; then exit 1; fi

echo 'A server in Pharo'
node "$checks/http.mjs" client $pharo
