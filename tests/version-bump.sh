#!/usr/bin/env bash
# Tests for the version-bump step of birb-merge (git-tag source).
# Run with: make test
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPT="$ROOT/libexec/birb-merge"

PASS=0
FAIL=0
pass() { PASS=$((PASS+1)); echo "ok   - $1"; }
fail() {
    FAIL=$((FAIL+1)); echo "FAIL - $1"
    local line
    while IFS= read -r line; do echo "       $line"; done <<< "${2:-}"
}

# Runs "$@" in a subshell, inside a fresh repo whose commits carry the given
# tags (oldest first), with birb-merge's functions loaded under its own
# `set -euo pipefail`. Prints the combined output, plain (no colors).
in_repo() {
    local tags="$1"; shift
    local dir
    dir="$(mktemp -d)"
    (
        cd "$dir" || exit 1
        git init -q
        git -c user.name=t -c user.email=t@t commit -q --allow-empty -m init
        local t
        for t in $tags; do
            git -c user.name=t -c user.email=t@t commit -q --allow-empty -m "$t"
            git tag "$t"
        done
        # shellcheck source=/dev/null
        source "$SCRIPT"
        # shellcheck disable=SC2034  # read by birb-merge's functions
        DRY_RUN=false ASSUME_YES=false NEW_TAG=""
        # shellcheck disable=SC2034
        PRESET_BUMP="${BUMP:-skip}" PRESET_BUMP_SET=true PRESET_TAG="${TAG:-false}"
        "$@"
    ) 2>&1 | sed $'s/\x1b\\[[0-9;]*m//g'
    local status="${PIPESTATUS[0]}"
    rm -rf "$dir"
    return "$status"
}

check() { # name, expected substring, command...
    local name="$1" want="$2"; shift 2
    local out
    if out="$("$@")" && [[ "$out" == *"$want"* ]]; then
        pass "$name"
    else
        fail "$name" "expected: $want"$'\n'"got: $out"
    fi
}

# Helpers run inside in_repo, with birb-merge's functions loaded.
current_version() { echo "[$(get_current_version git-tag)]"; }
bump_refused() { if bump_semver "$1" major; then echo "accepted"; else echo "refused"; fi; }

# Only a per-package tag: no crash, explicit skip.
check "learn-v0.2.0: no current version" "[]" in_repo "learn-v0.2.0" current_version
BUMP="patch" check "learn-v0.2.0: version bump step skips" \
    "tags are per package (learn-v0.2.0)" in_repo "learn-v0.2.0" manage_version_bump

# A plain semver tag: read and bumped.
check "v1.2.3: current version" "[1.2.3]" in_repo "v1.2.3" current_version
BUMP="minor" TAG="true" check "v1.2.3: --bump=minor --tag creates v1.3.0" "Tagged v1.3.0" \
    in_repo "v1.2.3" manage_version_bump

# Both kinds: the plain tag wins even when a per-package tag is newer.
check "v1.2.3 then learn-v0.2.0: current version" "[1.2.3]" \
    in_repo "v1.2.3 learn-v0.2.0" current_version

# bump_semver refuses what it cannot count, and copes with the rest.
check "bump_semver refuses learn-v0.2.0" "refused" in_repo "" bump_refused learn-v0.2.0
check "bump_semver: pre-release" "1.2.4" in_repo "" bump_semver 1.2.3-rc.1 patch
check "bump_semver: leading zero" "1.9.0" in_repo "" bump_semver 1.08.3 minor

echo ""
echo "$PASS passed, $FAIL failed"
[[ "$FAIL" -eq 0 ]]
