#!/bin/sh
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
TMP_DIR=$(mktemp -d "${TMPDIR:-/tmp}/wechattextreplace-manager.XXXXXX")
trap 'rm -rf "$TMP_DIR"' EXIT HUP INT TERM
cd "$ROOT"
for pair in \
    'WeChatTextReplacePluginManagerTests WeChatTextReplacePluginManagerTests' \
    'WeChatTextReplacePluginManagerMissingTests WeChatTextReplacePluginManagerMissingTests'
do
    set -- $pair
    /usr/bin/xcrun --sdk macosx clang -fobjc-arc -fblocks -fmodules -Wall -Wextra \
        -framework Foundation -I Sources \
        Sources/WeChatTextReplacePluginManager.m "tests/$1.m" -o "$TMP_DIR/$2"
    "$TMP_DIR/$2"
done
