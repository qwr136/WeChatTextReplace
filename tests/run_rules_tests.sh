#!/bin/sh
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
TMP_DIR=$(mktemp -d "${TMPDIR:-/tmp}/wechattextreplace-rules.XXXXXX")
trap 'rm -rf "$TMP_DIR"' EXIT HUP INT TERM
cd "$ROOT"
/usr/bin/xcrun --sdk macosx clang -fobjc-arc -fblocks -fmodules -Wall -Wextra \
    -framework Foundation -I Sources \
    Sources/WeChatTextReplaceRules.m tests/WeChatTextReplaceRulesTests.m \
    -o "$TMP_DIR/rules-tests"
"$TMP_DIR/rules-tests"
