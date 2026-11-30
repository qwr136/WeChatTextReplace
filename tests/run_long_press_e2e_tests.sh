#!/bin/sh
# Real XCUITest: requires macOS + installed Xcode and iOS Simulator. Total 900s.
# Usage: tests/run_long_press_e2e_tests.sh [fresh-output-directory]
# Optional: WECHATTEXTREPLACE_SIMULATOR_UDID=<existing-device-UDID>
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
export PYTHONDONTWRITEBYTECODE=1
exec python3 "$ROOT/tests/e2e/WeChatTextReplaceE2ERunner.py" "$@"
