#!/usr/bin/env bash
# Compares Pharo with the reference implementation, in both directions.
#
#     checks/run.sh VM IMAGE REFERENCE [COUNT] [LEVELS]
#
# IMAGE has the group `all` of the baseline. REFERENCE is the directory that build-reference.sh made.
# COUNT is the number of inputs, 2000 if it is not given. LEVELS is a list like "1 2 3 4".
# PYTHON is a Python with the module of requirements.txt. WORK keeps the files, else they are removed.

set -euo pipefail
vm=$1
image=$2
if command -v cygpath > /dev/null; then image=$(cygpath -w "$image"); fi
reference=$(cd "$3" && pwd)
count=${4:-2000}
levels=${5:-1 2 3 4}
python=${PYTHON:-python3}
checks=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)

if [ -z "${WORK:-}" ]; then
  WORK=$(mktemp -d)
  trap 'rm -rf "$WORK"' EXIT
fi
mkdir -p "$WORK"
export PYTHONDONTWRITEBYTECODE=1
testdata=$reference/source/tests/testdata

# The path of a file as Pharo and Python want it: on Windows, not the one of the shell.
path() {
  if command -v cygpath > /dev/null; then cygpath -m "$WORK/$1"; else echo "$WORK/$1"; fi
}

# Evaluates `BrotliCheck new` with these messages, and expects a report without anything wrong.
failed=0
pharo() {
  local report
  report=$("$vm" --headless "$image" --no-default-preferences eval "BrotliCheck new $1" 2>&1) || true
  echo "Pharo, $2: $report" | tail -n 25
  grep -q ', 0 wrong' <<< "$report" || failed=1
}

run() {
  "$python" "$checks/$@" || failed=1
}

echo "== The test files of the reference"
run files.py "$testdata" "$(path files.packed)" "$(path files.originals)"
pharo "read: '$(path files.packed)' comparedTo: '$(path files.originals)'" 'read'

echo "== $count inputs that the reference writes"
run inputs.py "$count" 1 "$(path originals)" "$testdata/alice29.txt" "$testdata/lcet10.txt" "$testdata/plrabn12.txt"
run reference.py pack "$(path originals)" "$(path packed)"
pharo "read: '$(path packed)' comparedTo: '$(path originals)'" 'read'
pharo "readInPieces: '$(path packed)' comparedTo: '$(path originals)'" 'read in pieces'

echo "== Damaged data"
run reference.py damage "$(path packed)" $((count * 5 / 2)) 1 "$(path damaged)" "$(path verdicts)"
pharo "judge: '$(path damaged)' comparedTo: '$(path verdicts)'" 'judge'
pharo "judgeInPieces: '$(path damaged)' comparedTo: '$(path verdicts)'" 'judge in pieces, and read on'

echo "== $count inputs that Pharo writes"
for level in $levels; do
  pharo "write: '$(path originals)' to: '$(path written)' level: $level" "write, level $level"
  run reference.py unpack "$(path written)" "$(path originals)"
  run command.py "$reference/brotli" "$(path written)" "$(path originals)"
  pharo "writeInPieces: '$(path originals)' to: '$(path written)' level: $level" "write in pieces, level $level"
  run reference.py unpack "$(path written)" "$(path originals)"
done

echo "== Dictionaries of the user and large windows"
export BROTLI_LIBRARY=${BROTLI_LIBRARY:-$reference/libbrotli-experimental.so}
run dictionaries.py make $((count / 5)) 1 "$(path dictionaries)" "$(path originals)" "$(path packed)"
pharo "read: '$(path packed)' comparedTo: '$(path originals)' dictionaries: '$(path dictionaries)'" 'read'
for level in $levels; do
  pharo "write: '$(path originals)' to: '$(path written)' level: $level dictionaries: '$(path dictionaries)'" "write, level $level"
  run dictionaries.py unpack "$(path dictionaries)" "$(path written)" "$(path originals)"
done

[ "$failed" = 0 ] && echo 'Everything agrees' || echo 'SOMETHING IS WRONG'
exit "$failed"
