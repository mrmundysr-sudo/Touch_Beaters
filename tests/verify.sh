#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
TMP_PROFILE="$(mktemp -d)"
trap 'rm -rf "$TMP_PROFILE"' EXIT
export XDG_DATA_HOME="$TMP_PROFILE" BEATERS_TEST_PROFILE=isolated
export HOME="$TMP_PROFILE"
export XDG_CONFIG_HOME="$TMP_PROFILE/config"
"${G:-godot}" --headless --script tests/gameplay.gd -- --smoke
"${G:-godot}" --headless --script tests/orbital.gd -- --smoke
"${G:-godot}" --headless --script tests/layouts.gd -- --smoke
