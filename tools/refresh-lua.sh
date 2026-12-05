#!/usr/bin/env bash
# Recompile every runtime MoonScript module and refresh its fingerprint
# sidecar. Run this after editing any .moon: moonc produces the .lua, the
# sidecar stores the sha256 of the .moon without a trailing newline, as the
# loader expects. Runtime modules are searched recursively; test/, tools/,
# moonscript/ (the embedded compiler, Lua only), tmp/ and .git/ are skipped.
set -euo pipefail

cd "$(dirname "$0")/.."

while IFS= read -r -d '' moon; do
    lua=${moon%.moon}.lua
    hash=$lua.sha256
    # `moonc -p` is the same compiler output as `moonc <file>`, on stdout.
    moonc -p "$moon" > "$lua"
    printf '%s' "$(sha256sum "$moon" | cut -d ' ' -f 1)" > "$hash"
    echo "refreshed $lua + $hash"
done < <(find . -type f -name '*.moon' \
    -not -path './test/*' \
    -not -path './tools/*' \
    -not -path './moonscript/*' \
    -not -path './tmp/*' \
    -not -path './.git/*' \
    -print0 | sort -z)
