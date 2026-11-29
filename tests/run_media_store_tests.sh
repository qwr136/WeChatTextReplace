#!/bin/sh
set -eu

wechattextreplace_root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
wechattextreplace_tmp=$(mktemp -d "${TMPDIR:-/tmp}/wechattextreplace-media-store.XXXXXX")
trap 'rm -rf "$wechattextreplace_tmp"' EXIT HUP INT TERM
cd "$wechattextreplace_root"

if [ "$(uname -s)" = Darwin ]; then
    /usr/bin/xcrun --sdk macosx clang -fobjc-arc -fblocks -Wall -Wextra -Werror \
        -mmacosx-version-min=11.0 -I Sources \
        -framework Foundation -framework ImageIO -framework CoreGraphics \
        Sources/WeChatTextReplaceMediaDecoder.m Sources/WeChatTextReplaceMediaStore.m \
        tests/WeChatTextReplaceMediaStoreTests.m \
        -o "$wechattextreplace_tmp/wechattextreplace-media-store-tests"
    "$wechattextreplace_tmp/wechattextreplace-media-store-tests"
else
    # Compile real Apple-target objects only. Never execute a Linux substitute or
    # report compilation as Foundation/ImageIO runtime coverage. CommonCrypto is
    # provided by libSystem on Apple platforms, not a separate framework.
    wechattextreplace_sdk=${WECHATTEXTREPLACE_IOS_SDK:-/root/theos/sdks/iPhoneOS16.5.sdk}
    wechattextreplace_clang=${WECHATTEXTREPLACE_CLANG:-clang}
    if [ ! -d "$wechattextreplace_sdk/System/Library/Frameworks/Foundation.framework" ]; then
        echo 'COMPILE NOT RUN: set WECHATTEXTREPLACE_IOS_SDK to an iPhoneOS SDK.' >&2
        exit 2
    fi
    for wechattextreplace_source in Sources/WeChatTextReplaceMediaDecoder.m \
        Sources/WeChatTextReplaceMediaStore.m tests/WeChatTextReplaceMediaStoreTests.m; do
        wechattextreplace_object=$(basename "$wechattextreplace_source" .m)
        "$wechattextreplace_clang" -target arm64-apple-ios15.0 -isysroot "$wechattextreplace_sdk" \
            -fobjc-arc -fblocks -Wall -Wextra -Werror -I Sources \
            -c "$wechattextreplace_source" -o "$wechattextreplace_tmp/$wechattextreplace_object.o"
        printf 'COMPILE PASS: arm64 iOS object %s\n' "$wechattextreplace_object"
    done
    echo 'RUNTIME NOT RUN: requires macOS + Xcode Command Line Tools; exit 2 is intentional.' >&2
    exit 2
fi
