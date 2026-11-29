#!/bin/sh
set -eu

# Actual Foundation + ImageIO production implementation; no model/mock decoder.
# Linux can cross-compile iOS objects, but cannot run these Apple framework tests.
if [ "$(uname -s)" != Darwin ]; then
    echo 'WeChatTextReplaceMediaDecoder: NOT RUN (requires macOS and Xcode Command Line Tools)' >&2
    exit 2
fi
wechattextreplace_root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
wechattextreplace_tmp=$(mktemp -d "${TMPDIR:-/tmp}/wechattextreplace-media.XXXXXX")
# macOS 15 hosted runners may abort on malformed ImageIO fixtures. Keep the
# process isolated so a decoder crash is surfaced as a nonzero step, not job loss.
ulimit -c 0 || true
trap 'rm -rf "$wechattextreplace_tmp"' EXIT HUP INT TERM
cd "$wechattextreplace_root"
/usr/bin/xcrun --sdk macosx clang -fobjc-arc -fblocks -Wall -Wextra -Werror \
    -mmacosx-version-min=11.0 -I Sources \
    -framework Foundation -framework ImageIO -framework CoreGraphics \
    Sources/WeChatTextReplaceMediaDecoder.m tests/WeChatTextReplaceMediaDecoderTests.m \
    -o "$wechattextreplace_tmp/wechattextreplace-media-tests"
"$wechattextreplace_tmp/wechattextreplace-media-tests"
