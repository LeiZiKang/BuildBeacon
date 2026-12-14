#!/usr/bin/env bash
# Check tracked changes and new sources, including files pending their first commit.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
files() {
    if [[ "$1" == --changed ]]; then
        git diff --name-only --diff-filter=ACMR -z "$(git merge-base "$2" HEAD)" -- '*.swift'
        git ls-files --others --exclude-standard -z -- '*.swift'
    else
        git ls-files --cached --others --exclude-standard -z -- '*.swift'
    fi
}
base="${2:-main}"
if [[ "${1:-}" == --changed ]]; then git merge-base "$base" HEAD >/dev/null; fi
files "${1:-}" "$base" | (
    failed=0
    while IFS= read -r -d '' file; do
        [[ -f "$file" ]] || continue
        count=$(awk 'END {print NR}' "$file")
        if (( count > 400 )); then
            printf '%s exceeds 400 lines (%s)\n' "$file" "$count"
            failed=1
        fi
    done
    exit "$failed"
)
echo 'Swift size check passed.'
