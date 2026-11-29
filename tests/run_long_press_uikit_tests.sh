#!/bin/sh
# macOS + installed Xcode/iOS Simulator only; no downloads, no CI edits.
# Usage: tests/run_long_press_uikit_tests.sh [report-directory]
# Optional: WECHATTEXTREPLACE_SIMULATOR_UDID selects an existing available iOS device.
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
exec python3 - "$ROOT" "$@" <<'PY'
import json
import os
from pathlib import Path
import platform
import plistlib
import shutil
import signal
import subprocess
import sys
import tempfile
import time

# One absolute 300-second deadline covers discovery, compilation, boot, install,
# launch and report retrieval. Every child is killed as a process group on timeout.
started = time.monotonic()
deadline = started + 300
root = Path(sys.argv[1])
output = Path(sys.argv[2]).resolve() if len(sys.argv) > 2 else root / 'artifacts/WeChatTextReplaceLongPressUIKit'
report_name = 'WeChatTextReplaceLongPressUIKit'
bundle_id = 'com.minis.WeChatTextReplaceLongPressUIKitTests'
log = None
active = None

def remaining():
    value = deadline - time.monotonic()
    if value <= 0:
        raise TimeoutError('WeChatTextReplace UIKit total deadline exceeded (300 seconds)')
    return value

def stop_child():
    global active
    if active is not None and active.poll() is None:
        try:
            os.killpg(active.pid, signal.SIGKILL)
        except ProcessLookupError:
            pass

def alarm_handler(signum, frame):
    stop_child()
    raise TimeoutError('WeChatTextReplace UIKit total deadline exceeded (300 seconds)')

def run(*args):
    global active
    remaining()
    print('$ ' + ' '.join(map(str, args)), flush=True)
    if log:
        log.write('$ ' + ' '.join(map(str, args)) + '\n')
        log.flush()
    active = subprocess.Popen(list(map(str, args)), stdout=subprocess.PIPE,
                              stderr=subprocess.STDOUT, text=True, start_new_session=True)
    try:
        text, _ = active.communicate(timeout=remaining())
    except BaseException:
        stop_child()
        raise
    code = active.returncode
    active = None
    if log:
        log.write(text + '\n')
        log.flush()
    if text:
        print(text, flush=True)
    if code:
        raise RuntimeError('Command failed (%d): %s\n%s' % (code, ' '.join(map(str, args)), text))
    return text.strip()

try:
    if platform.system() != 'Darwin':
        raise RuntimeError('Requires macOS with Xcode and an installed iOS Simulator; Linux cannot execute UIKit')
    if len(sys.argv) > 3:
        raise RuntimeError('Usage: run_long_press_uikit_tests.sh [report-directory]')
    output.mkdir(parents=True, exist_ok=True)
    # Never accept a stale PASS from an earlier invocation.
    for suffix in ('.json', '.txt', '-runner.json'):
        (output / (report_name + suffix)).unlink(missing_ok=True)
    log = (output / (report_name + '-build.log')).open('w', encoding='utf-8')
    signal.signal(signal.SIGALRM, alarm_handler)
    signal.setitimer(signal.ITIMER_REAL, remaining())
    sdk_version = tuple(int(part) for part in run('xcrun', '--sdk', 'iphonesimulator', '--show-sdk-version').split('.'))
    devices = json.loads(run('xcrun', 'simctl', 'list', 'devices', 'available', '--json'))['devices']
    candidates = []
    for runtime, entries in devices.items():
        if '.iOS-' not in runtime:
            continue
        runtime_version = tuple(int(part) for part in runtime.split('.iOS-', 1)[1].split('-'))
        if runtime_version > sdk_version:
            continue
        for device in entries:
            if device.get('isAvailable', True):
                candidates.append((runtime, device))
    chosen = os.environ.get('WECHATTEXTREPLACE_SIMULATOR_UDID')
    if chosen:
        candidates = [item for item in candidates if item[1]['udid'] == chosen]
    if not candidates:
        raise RuntimeError('No available installed iOS Simulator matches the requested UDID')
    candidates.sort(key=lambda item: (item[1]['state'] == 'Booted', 'iPhone' in item[1]['name'], item[0]), reverse=True)
    runtime, device = candidates[0]
    udid = device['udid']
    sdk = run('xcrun', '--sdk', 'iphonesimulator', '--show-sdk-path')
    arch = platform.machine()
    if arch not in ('arm64', 'x86_64'):
        raise RuntimeError('Unsupported Simulator architecture: ' + arch)
    with tempfile.TemporaryDirectory(prefix='WeChatTextReplaceUIKit-') as temporary:
        app = Path(temporary) / 'WeChatTextReplaceLongPressUIKitTests.app'
        app.mkdir()
        executable = 'WeChatTextReplaceLongPressUIKitTests'
        info = dict(CFBundleIdentifier=bundle_id, CFBundleExecutable=executable,
                    CFBundleName=executable, CFBundlePackageType='APPL',
                    CFBundleVersion='1', CFBundleShortVersionString='1.0',
                    MinimumOSVersion='15.0', UIDeviceFamily=[1, 2],
                    LSRequiresIPhoneOS=True, UILaunchScreen={})
        (app / 'Info.plist').write_bytes(plistlib.dumps(info))
        run('xcrun', '--sdk', 'iphonesimulator', 'clang',
            '-target', arch + '-apple-ios15.0-simulator', '-isysroot', sdk,
            '-fobjc-arc', '-fblocks', '-fmodules', '-Wall', '-Wextra',
            '-framework', 'Foundation', '-framework', 'UIKit', '-framework', 'CoreGraphics', '-framework', 'QuartzCore',
            '-I', root / 'Sources', root / 'tests/WeChatTextReplaceLongPressUIKitTests.m',
            '-o', app / executable)
        run('/usr/bin/codesign', '--force', '--sign', '-', app)
        if device['state'] != 'Booted':
            run('xcrun', 'simctl', 'boot', udid)
        run('xcrun', 'simctl', 'bootstatus', udid, '-b')
        run('xcrun', 'simctl', 'install', udid, app)
        container = Path(run('xcrun', 'simctl', 'get_app_container', udid, bundle_id, 'data'))
        documents = container / 'Documents'
        # Installed app data may survive an install; delete only this suite's files.
        for suffix in ('.json', '.txt'):
            (documents / (report_name + suffix)).unlink(missing_ok=True)
        run('xcrun', 'simctl', 'launch', '--terminate-running-process', udid, bundle_id)
        source = documents / (report_name + '.json')
        while not source.is_file():
            time.sleep(min(0.2, remaining()))
        report = json.loads(source.read_text(encoding='utf-8'))
        shutil.copy2(source, output / source.name)
        text_source = documents / (report_name + '.txt')
        if not text_source.is_file():
            raise RuntimeError('JSON exists but PASS/FAIL text report is missing')
        shutil.copy2(text_source, output / text_source.name)
        print(text_source.read_text(encoding='utf-8'), end='')
        cases = report.get('cases', [])
        if (report.get('suite') != report_name or report.get('completed') is not True
                or report.get('main_thread') is not True or not cases
                or report.get('total') != len(cases)
                or len({case['name'] for case in cases}) != len(cases)
                or any(case.get('passed') is not True for case in cases)
                or report.get('failed') != 0 or report.get('passed') != len(cases)):
            raise RuntimeError('UIKit regression failed or report is incomplete; see JSON/text report')
        # Stop the dedicated test app, but do not shut down a user-owned simulator.
        run('xcrun', 'simctl', 'terminate', udid, bundle_id)
    (output / (report_name + '-runner.json')).write_text(json.dumps({
        'status': 'PASS', 'simulator_udid': udid, 'runtime': runtime,
        'architecture': arch, 'seconds': round(time.monotonic() - started, 3),
        'deadline_seconds': 300, 'scope': 'Simulator UIKit, not WeChat device validation'
    }, indent=2) + '\n', encoding='utf-8')
    print('WeChatTextReplace UIKit reports: ' + str(output))
except Exception as error:
    stop_child()
    message = 'WeChatTextReplace FAIL: ' + str(error)
    print(message, file=sys.stderr)
    if log:
        log.write(message + '\n')
        (output / (report_name + '-runner.json')).write_text(json.dumps({
            'status': 'FAIL', 'error': str(error),
            'seconds': round(time.monotonic() - started, 3), 'deadline_seconds': 300
        }, indent=2) + '\n', encoding='utf-8')
    sys.exit(1)
finally:
    if platform.system() == 'Darwin':
        signal.setitimer(signal.ITIMER_REAL, 0)
    if log:
        log.close()
PY
