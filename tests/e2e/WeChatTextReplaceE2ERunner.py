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
DEADLINE = START + 900
ROOT = Path(__file__).resolve().parents[2]
OUT = Path(sys.argv[1]).resolve() if len(sys.argv) == 2 else ROOT / 'artifacts/WeChatTextReplaceLongPressE2E'
ACTIVE = None
LOG = None
UDID = None
COMMAND_INDEX = 0
MODES = ('plain', 'empty_image', 'short_tap', 'opaque', 'disabled', 'drift',
         'late_text', 'late_remove', 'late_black', 'late_control', 'late_disabled', 'release_boundary',
         'role_nav', 'role_member', 'role_body', 'diagnostic_off', 'diagnostic_reenabled', 'role_button',
         'role_wrapped_button', 'replaced_rule_edit', 'replaced_rule_restore')
TEST_COUNT = len(MODES)

def remaining():
    return max(0.0, DEADLINE - time.monotonic())

def stop():
    if ACTIVE is not None and ACTIVE.poll() is None:
        try:
            os.killpg(ACTIVE.pid, signal.SIGKILL)
        except ProcessLookupError:
            return
        except PermissionError:
            # Some simulator-owned descendants reject group signals; stop the direct child.
            try:
                ACTIVE.terminate()
            except ProcessLookupError:
                return
            try:
                ACTIVE.wait(timeout=5)
            except subprocess.TimeoutExpired:
                try:
                    ACTIVE.kill()
                except ProcessLookupError:
                    pass

def alarm(signum, frame):
    stop()
    raise TimeoutError('WeChatTextReplace E2E total 900-second timeout')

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
    destination = OUT / 'WeChatTextReplace-host-diagnostics'
    destination.mkdir(exist_ok=True)
    documents = None
    deadline = time.monotonic() + min(45.0, max(0.0, remaining() - 2.0))
    last_error = None
    while time.monotonic() < deadline and remaining() > 2:
        try:
            raw = run('xcrun', 'simctl', 'get_app_container', UDID, BUNDLE, 'data',
                      budget=min(18.0, remaining() - 2.0)).strip()
            candidate = Path(raw) / 'Documents'
            if candidate.is_dir():
                documents = candidate
                break
            last_error = 'app Documents directory not present yet'
        except Exception as error:
            last_error = str(error)
        time.sleep(min(0.5, max(0.0, deadline - time.monotonic())))
    expected = {'WeChatTextReplaceE2E-' + mode + '.json' for mode in MODES}
    if documents is None:
        LOG.write('Diagnostic collection failed to locate host Documents: ' + str(last_error) + '\n')
        LOG.flush()
        return False

    copied = set()
    while time.monotonic() < deadline and remaining() > 2:
        for name in expected - copied:
            path = documents / name
            try:
                if path.is_file():
                    # Each host launch deletes its prior case report before writing a fresh snapshot.
                    # Simulator device and macOS runner clocks can differ; mtimes are not evidence of freshness.
                    shutil.copy2(path, destination / name)
                    copied.add(name)
            except OSError as error:
                last_error = str(error)
        if expected <= copied:
            return True
        time.sleep(min(0.5, max(0.0, deadline - time.monotonic())))

    LOG.write('Diagnostic collection incomplete; missing=' + ','.join(sorted(expected - copied)) +
              '; last_error=' + str(last_error) + '\n')
    LOG.flush()
    return False

def verify_trace_closure():
    if not collect_diagnostics():
        raise RuntimeError('All %d current host diagnostic files are required' % TEST_COUNT)
    checks = {}
    for mode in MODES:
        path = OUT / 'WeChatTextReplace-host-diagnostics' / ('WeChatTextReplaceE2E-' + mode + '.json')
        report = json.loads(path.read_text())
        if (type(report) is not dict or report.get('case') != mode
                or report.get('source') != 'WeChatTextReplace 原词预填验证'
                or type(report.get('process_id')) is not int or report['process_id'] <= 0
                or type(report.get('scene_id')) is not str or not report['scene_id']
                or report.get('main_thread') is not True or report.get('key_window') is not True
                or type(report.get('enabled')) is not bool
                or type(report.get('diagnostic_enabled')) is not bool
                or type(report.get('diagnostic_stages')) is not list
                or not all(type(line) is str for line in report['diagnostic_stages'])
                or type(report.get('mutations')) is not list
                or type(report.get('release_events')) is not list):
            raise RuntimeError('Malformed or mismatched live host diagnostic schema: ' + mode)
        if report['diagnostic_enabled'] is not (mode != 'diagnostic_off'):
            raise RuntimeError('Unexpected production diagnostic preference: ' + mode)
        transitions = report.get('diagnostic_transitions')
        expected_transitions = [False, True] if mode == 'diagnostic_reenabled' else [mode != 'diagnostic_off']
        if (type(transitions) is not list or len(transitions) != len(expected_transitions)
                or any(type(item) is not dict or item.get('enabled') is not expected
                       or type(item.get('process_id')) is not int or item['process_id'] != report['process_id']
                       for item, expected in zip(transitions, expected_transitions))):
            raise RuntimeError('Diagnostic preference transitions must belong to this same process: ' + mode)
        gestures = report.get('gestures')
        if (type(gestures) is not list or len(gestures) != 1
                or type(gestures[0]) is not dict
                or gestures[0].get('class') != 'WeChatTextReplaceLongPressRecognizer'
                or type(gestures[0].get('enabled')) is not bool
                or type(gestures[0].get('state')) is not int
                or type(gestures[0].get('duration')) not in (int, float)
                or gestures[0]['duration'] != 0.50):
            raise RuntimeError('Expected one real production recognizer with a 0.50-second threshold: ' + mode)
        if mode == 'diagnostic_off':
            if (report['diagnostic_stages'] != [] or report['enabled'] is not True
                    or report.get('presented_class') != 'UIAlertController'
                    or report.get('presented_title') != '添加词句规则'
                    or report.get('prefill') != report['source']):
                raise RuntimeError('Diagnostics OFF requires a real prefilled production popup AND empty traces')
            checks[mode] = {'candidate_ids': [], 'process_id': report['process_id'],
                            'diagnostic_enabled': False, 'status': 'PASS'}
            continue
        if not report['diagnostic_stages']:
            raise RuntimeError('Diagnostic-enabled scenarios require recorded production events: ' + mode)
        groups = {}
        for line in report['diagnostic_stages']:
            match = re.search(r'87#([1-9][0-9]*) (.*)', line)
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
        elif mode in ('plain', 'empty_image', 'drift', 'release_boundary', 'role_nav', 'role_member',
                      'diagnostic_reenabled', 'role_button', 'role_wrapped_button', 'replaced_rule_edit', 'replaced_rule_restore'):
            successes = {key: lines for key, lines in candidates.items()
                         if all(event in lines for event in ('touch_text_candidate', 'gesture_began', 'popup_present_requested'))
                         and any('lifecycle_' in line for line in lines)}
            required = 3 if mode in ('drift', 'release_boundary') else 1
            if len(successes) != required:
                raise RuntimeError('Expected %d same-ID candidate/Began/popup closures for %s, got %d' % (required, mode, len(successes)))
            if mode == 'replaced_rule_edit':
                rules = report.get('rules')
                if (type(rules) is not list or len(rules) != 1 or type(rules[0]) is not dict
                        or rules[0].get('source') != report['source'] or rules[0].get('replacement') != 'BC'
                        or report.get('rule_count') != 1 or report.get('effective_display') != 'BC'
                        or report.get('edit_popup_title') != '编辑已有词句规则'
                        or report.get('edit_popup_source') != report['source']
                        or report.get('edit_popup_replacement') != 'B'):
                    raise RuntimeError('Rendered replacement long press must edit the original rule in place, not add a chain')
            if mode == 'role_button':
                if not all(any(line.startswith('role_probe kind=3 root=role_label ') and
                               'attempt=1 first=matched ' in line and 'read=1' in line for line in lines)
                           for lines in successes.values()):
                    raise RuntimeError('The real button hold must record its same-ID precise admission probe')
                if type(report.get('button_action_count')) is not int or report['button_action_count'] != 1:
                    raise RuntimeError('One real short tap must fire once; the subsequent hold must not fire the native button')
                short_ids = [key for key, lines in candidates.items() if 'popup_present_requested' not in lines
                             and any('lifecycle_terminal' in line and 'state=failed' in line for line in lines)
                             and any('lifecycle_reset' in line for line in lines)]
                if not short_ids:
                    raise RuntimeError('The native button tap requires a distinct failed/reset trace before its hold')
            if mode == 'role_wrapped_button':
                short = report.get('role4_short_touch')
                if (type(short) is not dict or short.get('view_class') != 'UITableViewCellContentView'
                        or type(short.get('phase')) is not int or short['phase'] != 3
                        or type(short.get('process_id')) is not int or short['process_id'] != report['process_id']
                        or type(short.get('trace_id')) is not int or short['trace_id'] <= 0):
                    raise RuntimeError('Wrapped button short tap must actually end on the real cell content view')
                short_id = str(short['trace_id'])
                short_lines = candidates.get(short_id, [])
                if (set(candidates) != set(successes) | {short_id} or short_id in successes
                        or not any(line.startswith('lifecycle_terminal ') and 'state=failed' in line for line in short_lines)
                        or not any(line.startswith('lifecycle_reset') for line in short_lines)
                        or 'gesture_began' in short_lines or 'popup_present_requested' in short_lines):
                    raise RuntimeError('Wrapped button short tap must close as a separate failed/reset trace')
                for lines in successes.values():
                    if not all(any(re.fullmatch(r'candidate_revalidated phase=' + phase +
                                               r' root=UITableViewCellConte hit=UITableViewCellConte drift=0', line)
                                   for line in lines) for phase in ('should_begin', 'began', 'present')):
                        raise RuntimeError('Wrapped button must revalidate the real touch root on the same trace')
            if mode in ('role_nav', 'role_member', 'role_button', 'role_wrapped_button'):
                kind = {'role_nav': '1', 'role_member': '2', 'role_button': '3', 'role_wrapped_button': '4'}[mode]
                if not all(any(re.match(r'candidate_role kind=' + kind + r'(?: |$)', line) for line in lines)
                           for lines in successes.values()):
                    raise RuntimeError('Successful role candidate lacks its exact kind under the same trace ID: ' + mode)
            for key, lines in successes.items():
                if not all(any('candidate_revalidated' in line and 'phase=' + phase in line for line in lines)
                           for phase in ('began', 'present')):
                    raise RuntimeError('Successful popup lacks same-ID Began/presentation revalidation: ' + key)
            if mode in ('replaced_rule_edit', 'replaced_rule_restore'):
                if (type(report.get('edit_popup_actions')) is not list or len(report['edit_popup_actions']) != 3 or
                        set(report['edit_popup_actions']) != {'取消', '恢复原文', '保存'}):
                    raise RuntimeError('The native editor must show exactly three separated Restore / Save / Cancel rows')
            if mode == 'replaced_rule_edit':
                rules = report.get('rules')
                if (type(rules) is not list or len(rules) != 1 or type(rules[0]) is not dict
                        or rules[0].get('source') != report['source'] or rules[0].get('replacement') != 'BC'
                        or report.get('rule_count') != 1 or report.get('effective_display') != 'BC'
                        or report.get('rules_before_edit') != [dict(source=report['source'], replacement='B')]
                        or report.get('edit_popup_title') != '编辑已有词句规则'
                        or report.get('edit_popup_source') != report['source']
                        or report.get('edit_popup_replacement') != 'B'):
                    raise RuntimeError('Long-pressing rendered replacement must edit the original rule in place and immediately display the new result')
            elif mode == 'replaced_rule_restore':
                if (type(report.get('edit_popup_actions')) is not list or
                        len(report['edit_popup_actions']) != 3 or
                        set(report['edit_popup_actions']) != {'取消', '恢复原文', '保存'}):
                    raise RuntimeError('The native editor must show exactly the three separated Restore / Save / Cancel actions')
                if (report.get('rules_before_edit') != [dict(source=report['source'], replacement='B')]
                        or report.get('effective_display_before_edit') != 'B'
                        or report.get('rules') != [] or report.get('rule_count') != 0
                        or report.get('effective_display') != report['source']
                        or report.get('edit_popup_title') != '编辑已有词句规则'
                        or report.get('edit_popup_source') != report['source']
                        or report.get('edit_popup_replacement') != 'B'
                        or '恢复原文' not in report.get('edit_popup_actions', [])):
                    raise RuntimeError('Restore action must remove only the original mapping and immediately redisplay raw source')
            if mode == 'release_boundary':
                if set(successes) != set(candidates):
                    raise RuntimeError('Every near-threshold candidate must present successfully')
                records = report.get('release_events', [])
                starts = [item for item in records if item.get('event') == 'began']
                if len(starts) != 3 or [item.get('press_index') for item in starts] != [1, 2, 3]:
                    raise RuntimeError('Expected three actual UIKit touch beginnings in one process')
                if {str(item.get('trace_id')) for item in starts} != set(successes):
                    raise RuntimeError('Actual UIKit touch IDs do not match three successful production traces')
                for item in starts:
                    key = str(item['trace_id'])
                    lines = successes[key]
                    finishes = [record for record in records if record.get('trace_id') == item['trace_id']
                                and record.get('event') in ('ended', 'cancelled')]
                    if (item.get('phase') != 0 or item.get('touch_view_is_container') is not True
                            or item.get('process_id') != report.get('process_id') or len(finishes) != 1):
                        raise RuntimeError('Actual near-threshold UIKit touch lacks its matching end/cancel: ' + key)
                    finish = finishes[0]
                    expected_phase = 3 if finish['event'] == 'ended' else 4
                    if (finish.get('phase') != expected_phase or finish.get('touch_view_is_container') is not True
                            or finish.get('process_id') != report.get('process_id')):
                        raise RuntimeError('Near-threshold release/cancel record is not from the same live touch host')
                    if (not any('lifecycle_terminal' in line and ('state=ended' in line or 'state=cancelled' in line) for line in lines)
                            or not any('lifecycle_reset' in line for line in lines)
                            or any('popup_rejected_state_changed' in line for line in lines)):
                        raise RuntimeError('Near-threshold Began/present/terminal/reset closure failed for ' + key)
            if mode == 'drift':
                for key, lines in successes.items():
                    if not all(any('candidate_revalidated' in line and 'phase=' + phase in line and 'drift=1' in line for line in lines)
                               for phase in ('began', 'present')):
                        raise RuntimeError('Drift must revalidate the bound candidate at Began and presentation with drift=1 under ID ' + key)
        else:
            if any('popup_present_requested' in lines for lines in groups.values()):
                raise RuntimeError('A rejection scenario requested a production popup: ' + mode)
            if mode == 'role_body' and (candidates or any('candidate_role kind=2' in line for lines in groups.values() for line in lines)):
                raise RuntimeError('Identical body text must not be admitted as the nickname label')
            if mode.startswith('late_') and not candidates:
                raise RuntimeError('Late mutation must occur after a real admitted candidate: ' + mode)
        if mode == 'drift' or mode.startswith('late_'):
            mutations = report.get('mutations', [])
            expected_count = 3 if mode == 'drift' else 1
            if len(mutations) != expected_count or [item['press_index'] for item in mutations] != list(range(1, expected_count + 1)):
                raise RuntimeError('Real touchesBegan mutation count mismatch for ' + mode)
            for item in mutations:
                if (item['initial_hit_class'] != 'WeChatTextReplaceE2EMutatingContainer'
                        or item['initial_touch_view_class'] != 'WeChatTextReplaceE2EMutatingContainer'
                        or item['touch_view_class_after'] != 'WeChatTextReplaceE2EMutatingContainer'
                        or item['touch_still_original'] is not True
                        or type(item['delay_seconds']) not in (int, float)
                        or not (0.10 <= item['delay_seconds'] < 0.45)):
                    raise RuntimeError('Mutation did not occur between actual touch-down and Began: ' + mode)
                if mode in ('drift', 'late_black', 'late_control'):
                    expected_hit = 'UIControl' if mode == 'late_control' else 'WeChatTextReplaceE2EDriftOverlay'
                    if (item['hit_is_overlay'] is not True or item['mutated_hit_class'] != expected_hit
                            or item['overlay_interactive'] is not True or item['overlay_children'] != 0):
                        raise RuntimeError('Actual window hitTest did not drift to an interactive label-free overlay: ' + mode)
                if mode == 'drift' and (item['overlay_is_control'] is not False or item['overlay_opaque'] is not False):
                    raise RuntimeError('Drift fixture must be a transparent non-control view')
                if mode == 'late_text' and item['text_unchanged'] is not False:
                    raise RuntimeError('Late text mutation did not execute')
                if mode == 'late_remove' and item['label_attached'] is not False:
                    raise RuntimeError('Late label removal did not execute')
                if mode == 'late_black' and item['overlay_opaque'] is not True:
                    raise RuntimeError('Late black obstruction did not execute')
                if mode == 'late_control' and item['overlay_is_control'] is not True:
                    raise RuntimeError('Late UIControl obstruction did not execute')
                if mode == 'late_disabled' and item['enabled'] is not False:
                    raise RuntimeError('Late switch disable did not execute')
        checks[mode] = {'candidate_ids': list(candidates), 'process_id': report.get('process_id'), 'status': 'PASS'}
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
    if (summary.get('totalTestCount') != TEST_COUNT or summary.get('passedTests') != TEST_COUNT
            or summary.get('failedTests') != 0 or summary.get('skippedTests') != 0):
        raise RuntimeError('Expected exactly %d passing, zero skipped XCUITests; see xcresult summary' % TEST_COUNT)
    verify_trace_closure()
    return dict(status='PASS', tests=TEST_COUNT, trace_closure='PASS', simulator=UDID, runtime=runtime,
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
    status['deadline_seconds'] = 900
    if OUT.is_dir():
        (OUT / 'WeChatTextReplaceE2E-runner.json').write_text(json.dumps(status, indent=2) + '\n')
    if platform.system() == 'Darwin':
        signal.setitimer(signal.ITIMER_REAL, 0)
    if LOG:
        LOG.close()
print('WeChatTextReplace E2E ' + status.get('status', 'FAIL') + ': ' + str(OUT), flush=True)
sys.exit(exit_code)
