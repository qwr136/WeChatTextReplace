#!/usr/bin/env python3
"""Bounded real XCUITest run. Requires macOS/Xcode; never substitutes fake gestures."""
import json
import os
from pathlib import Path
import platform
import re
import shutil
import signal
import subprocess
import sys
import time
from WeChatTextReplaceE2EProject import BUNDLE, generate

START = time.monotonic()
START_WALL = time.time()
DEADLINE = START + 300
ROOT = Path(__file__).resolve().parents[2]
OUT = Path(sys.argv[1]).resolve() if len(sys.argv) == 2 else ROOT / 'artifacts/WeChatTextReplaceLongPressE2E'
ACTIVE = None
LOG = None
UDID = None
COMMAND_INDEX = 0

def remaining():
    return max(0.0, DEADLINE - time.monotonic())

def stop():
    if ACTIVE is not None and ACTIVE.poll() is None:
        try:
            os.killpg(ACTIVE.pid, signal.SIGKILL)
        except ProcessLookupError:
            pass

def alarm(signum, frame):
    stop()
    raise TimeoutError('WeChatTextReplace E2E total 300-second timeout')

def run(*args, budget=None):
    global ACTIVE, COMMAND_INDEX
    seconds = min(remaining(), budget if budget is not None else remaining())
    if seconds < 0.1:
        raise TimeoutError('WeChatTextReplace E2E deadline exhausted')
    COMMAND_INDEX += 1
    path = OUT / ('WeChatTextReplace-command-%02d.log' % COMMAND_INDEX)
    line = '$ ' + ' '.join(map(str, args))
    print(line, flush=True)
    LOG.write(line + '\n')
    LOG.flush()
    with path.open('w', encoding='utf-8') as stream:
        ACTIVE = subprocess.Popen(list(map(str, args)), stdout=stream, stderr=subprocess.STDOUT, start_new_session=True)
        try:
            code = ACTIVE.wait(timeout=seconds)
        except BaseException:
            stop()
            raise
        finally:
            text = path.read_text(encoding='utf-8', errors='replace')
            LOG.write(text + '\n')
            LOG.flush()
    ACTIVE = None
    if code:
        raise RuntimeError('Exit %d: %s (see %s)' % (code, line, path.name))
    return text

def collect_diagnostics():
    if not UDID or remaining() < 2:
        return False
    try:
        container = Path(run('xcrun', 'simctl', 'get_app_container', UDID, BUNDLE, 'data', budget=min(8, remaining())).strip())
        destination = OUT / 'WeChatTextReplace-host-diagnostics'
        destination.mkdir(exist_ok=True)
        copied = set()
        for path in (container / 'Documents').glob('WeChatTextReplaceE2E-*.json'):
            if path.stat().st_mtime < START_WALL - 2:
                continue
            shutil.copy2(path, destination / path.name)
            copied.add(path.name)
        expected = {'WeChatTextReplaceE2E-' + mode + '.json' for mode in ('plain', 'empty_image', 'short_tap', 'opaque', 'disabled')}
        return expected <= copied
    except Exception as error:
        LOG.write('Diagnostic collection failed: ' + str(error) + '\n')
        LOG.flush()
        return False

def verify_trace_closure():
    if not collect_diagnostics():
        raise RuntimeError('All five current host diagnostic files are required')
    checks = {}
    for mode in ('plain', 'empty_image', 'short_tap'):
        path = OUT / 'WeChatTextReplace-host-diagnostics' / ('WeChatTextReplaceE2E-' + mode + '.json')
        report = json.loads(path.read_text())
        groups = {}
        for line in report['diagnostic_stages']:
            match = re.search(r'79#([1-9][0-9]*) (.*)', line)
            if match:
                groups.setdefault(match[1], []).append(match[2])
        candidates = {key: lines for key, lines in groups.items() if 'touch_text_candidate' in lines}
        if mode == 'short_tap':
            if len(candidates) < 2:
                raise RuntimeError('Two real short taps must create different nonzero trace IDs')
            for key, lines in candidates.items():
                joined = '\n'.join(lines)
                if ('lifecycle_touches_began' not in joined or 'lifecycle_terminal' not in joined
                        or 'state=failed' not in joined or 'lifecycle_reset' not in joined
                        or 'gesture_began' in lines or 'popup_present_requested' in lines):
                    raise RuntimeError('Short-tap Failed/reset trace closure missing for ID ' + key)
                begins = [line for line in lines if 'lifecycle_touches_began' in line]
                if not all('maxDistance=0.00' in line for line in begins):
                    raise RuntimeError('New short-tap movement baseline was not reset')
        else:
            if not any(all(event in lines for event in ('touch_text_candidate', 'gesture_began', 'popup_present_requested'))
                       and any('lifecycle_' in line for line in lines) for lines in candidates.values()):
                raise RuntimeError('Candidate/Began/popup/lifecycle do not share an ID for ' + mode)
        checks[mode] = {'candidate_ids': list(candidates), 'status': 'PASS'}
    (OUT / 'WeChatTextReplaceE2E-trace-closure.json').write_text(json.dumps(checks, indent=2) + '\n')

def main():
    global LOG, UDID
    if len(sys.argv) > 2:
        raise RuntimeError('Usage: run_long_press_e2e_tests.sh [OUTPUT_DIRECTORY]')
    OUT.mkdir(parents=True, exist_ok=True)
    # Reject reused results rather than letting an old xcresult masquerade as this run.
    result = OUT / 'WeChatTextReplaceLongPressE2E.xcresult'
    if result.exists():
        raise RuntimeError('Output already contains an xcresult; use a fresh output directory')
    LOG = (OUT / 'WeChatTextReplaceE2E-runner.log').open('w', encoding='utf-8')
    if platform.system() != 'Darwin':
        raise RuntimeError('Real XCUITest requires macOS with Xcode and installed iOS Simulator; not skipped')
    signal.signal(signal.SIGALRM, alarm)
    signal.setitimer(signal.ITIMER_REAL, remaining())
    project = generate(ROOT, OUT / 'WeChatTextReplace-generated-project')
    run('xcrun', 'xcodebuild', '-version')
    sdk = tuple(map(int, run('xcrun', '--sdk', 'iphonesimulator', '--show-sdk-version').strip().split('.')))
    devices = json.loads(run('xcrun', 'simctl', 'list', 'devices', 'available', '--json'))['devices']
    candidates = []
    requested = os.environ.get('WECHATTEXTREPLACE_SIMULATOR_UDID')
    for runtime, entries in devices.items():
        if '.iOS-' not in runtime:
            continue
        version = tuple(map(int, runtime.split('.iOS-', 1)[1].split('-')))
        if version > sdk or version < (15,):
            continue
        for device in entries:
            if device.get('isAvailable', True) and (not requested or device['udid'] == requested):
                candidates.append((device['state'] == 'Booted', 'iPhone' in device['name'], version, runtime, device))
    if not candidates:
        raise RuntimeError('No compatible installed iOS Simulator; no runtime is downloaded')
    candidates.sort(key=lambda item: item[:3], reverse=True)
    _, _, _, runtime, device = candidates[0]
    UDID = device['udid']
    if device['state'] != 'Booted':
        run('xcrun', 'simctl', 'boot', UDID)
    run('xcrun', 'simctl', 'bootstatus', UDID, '-b')
    # Reserve 25 seconds of the same deadline for xcresult and host diagnostics.
    run('xcrun', 'xcodebuild', 'test', '-project', project, '-scheme', 'WeChatTextReplaceE2E',
        '-configuration', 'Debug', '-sdk', 'iphonesimulator', '-destination', 'id=' + UDID,
        '-destination-timeout', '20', '-parallel-testing-enabled', 'NO',
        '-maximum-concurrent-test-simulator-destinations', '1', '-disableAutomaticPackageResolution',
        '-derivedDataPath', OUT / 'WeChatTextReplace-derived-data', '-resultBundlePath', result,
        'CODE_SIGNING_ALLOWED=NO', budget=remaining() - 25)
    summary = json.loads(run('xcrun', 'xcresulttool', 'get', 'test-results', 'summary', '--path', result))
    (OUT / 'WeChatTextReplaceE2E-summary.json').write_text(json.dumps(summary, indent=2, ensure_ascii=False) + '\n')
    if (summary.get('totalTestCount') != 5 or summary.get('passedTests') != 5
            or summary.get('failedTests') != 0 or summary.get('skippedTests') != 0):
        raise RuntimeError('Expected exactly 5 passing, zero skipped XCUITests; see xcresult summary')
    verify_trace_closure()
    return dict(status='PASS', tests=5, trace_closure='PASS', simulator=UDID, runtime=runtime,
                scope='Real XCUI input + production UIKit hooks/editor/store; not WeChat device validation')

status = {}
exit_code = 1
try:
    status = main()
    exit_code = 0
except Exception as error:
    stop()
    status = dict(status='FAIL', error=str(error))
    print('WeChatTextReplace E2E FAIL: ' + str(error), file=sys.stderr, flush=True)
finally:
    if LOG:
        collect_diagnostics()
    status['seconds'] = round(time.monotonic() - START, 3)
    status['deadline_seconds'] = 300
    if OUT.is_dir():
        (OUT / 'WeChatTextReplaceE2E-runner.json').write_text(json.dumps(status, indent=2) + '\n')
    if platform.system() == 'Darwin':
        signal.setitimer(signal.ITIMER_REAL, 0)
    if LOG:
        LOG.close()
print('WeChatTextReplace E2E ' + status.get('status', 'FAIL') + ': ' + str(OUT), flush=True)
sys.exit(exit_code)
