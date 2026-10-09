#!/bin/sh
# Usage : test/run.sh [nom ...]   (sans argument : tous les test/test_*.moon sauf test_chess)
# Compile les .moon (racine + test/) puis exécute les tests sous LuaJIT.
set -e
cd "$(dirname "$0")/.."
for f in *.moon test/*.moon; do
  [ -e "$f" ] || continue
  l="${f%.moon}.lua"
  if [ ! -e "$l" ] || [ "$f" -nt "$l" ]; then moonc "$f" >/dev/null; fi
done
if [ $# -gt 0 ]; then tests="$*"; else
  tests=$(ls test/test_*.moon | sed 's|test/test_||;s|\.moon||' | grep -v '^chess$' || true)
fi
rc=0
for t in $tests; do
  echo "== $t"
  LUA_PATH='./?.lua;;' luajit "test/test_$t.lua" || rc=1
done
exit $rc
