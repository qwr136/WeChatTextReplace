"""Trace JSON contract tests. Execute the real verifier, not UIKit or fake touch input."""
import ast
import json
from pathlib import Path
import re
import tempfile
import unittest

ROOT = Path(__file__).resolve().parent.parent
RUNNER = ROOT / 'tests/e2e/WeChatTextReplaceE2ERunner.py'


def verifier(output):
    tree = ast.parse(RUNNER.read_text())
    functions = [node for node in tree.body if isinstance(node, ast.FunctionDef)
                 and node.name == 'verify_trace_closure']
    modes = next(ast.literal_eval(node.value) for node in tree.body
                 if isinstance(node, ast.Assign)
                 and any(isinstance(t, ast.Name) and t.id == 'MODES' for t in node.targets))
    assert len(functions) == 1
    env = dict(json=json, re=re, OUT=output, MODES=modes, TEST_COUNT=len(modes),
               collect_diagnostics=lambda: True)
    exec(compile(ast.Module(body=functions, type_ignores=[]), str(RUNNER), 'exec'), env)
    return env['verify_trace_closure'], modes


def reports(modes):
    data = {}
    for mode in modes:
        stages, mutations = [], []
        count = 3 if mode in ('drift', 'release_boundary') else 2 if mode == 'short_tap' else 1
        for index in range(1, count + 1):
            if mode not in ('opaque', 'disabled', 'role_body'):
                events = ['touch_text_candidate']
                if mode == 'short_tap':
                    events += ['lifecycle_touches_began maxDistance=0.00',
                               'lifecycle_terminal state=failed', 'lifecycle_reset state=failed']
                elif mode in ('plain', 'empty_image', 'drift', 'release_boundary', 'role_nav', 'role_member'):
                    events += ['gesture_began', 'popup_present_requested', 'lifecycle_reset']
                    if mode in ('role_nav', 'role_member'):
                        events += ['candidate_role kind=' + ('1' if mode == 'role_nav' else '2')]
                    if mode == 'release_boundary':
                        events += ['lifecycle_terminal state=ended']
                    if mode == 'drift':
                        events += ['candidate_revalidated phase=began drift=1',
                                   'candidate_revalidated phase=present drift=1']
                stages += ['0.000 87#%d %s' % (index, event) for event in events]
            if mode == 'drift' or mode.startswith('late_'):
                control = mode == 'late_control'
                mutations.append(dict(press_index=index, delay_seconds=0.125,
                    initial_hit_class='WeChatTextReplaceE2EMutatingContainer',
                    initial_touch_view_class='WeChatTextReplaceE2EMutatingContainer',
                    touch_view_class_after='WeChatTextReplaceE2EMutatingContainer',
                    touch_still_original=True, hit_is_overlay=True, overlay_interactive=True,
                    mutated_hit_class='UIControl' if control else 'WeChatTextReplaceE2EDriftOverlay',
                    overlay_children=0, overlay_is_control=control, overlay_opaque=mode == 'late_black',
                    label_attached=mode != 'late_remove', text_unchanged=mode != 'late_text',
                    enabled=mode != 'late_disabled'))
        release = []
        if mode == 'release_boundary':
            for index in (1, 2, 3):
                release += [dict(event='began', press_index=index, trace_id=index, phase=0, touch_view_is_container=True, process_id=100),
                            dict(event='ended', press_index=index, trace_id=index, phase=3, touch_view_is_container=True, process_id=100)]
        if mode == 'diagnostic_off':
            stages = []
        elif not stages:
            stages = ['0.000 installer_requested']
        elif mode in ('plain', 'empty_image', 'release_boundary', 'role_nav', 'role_member',
                      'diagnostic_reenabled', 'role_button'):
            for index in range(1, count + 1):
                if mode in ('diagnostic_reenabled', 'role_button'):
                    stages += ['0.000 87#%d %s' % (index, event) for event in
                               ('gesture_began', 'popup_present_requested', 'lifecycle_reset')]
                stages += ['0.000 87#%d candidate_revalidated phase=%s' % (index, phase)
                           for phase in ('began', 'present')]
                if mode == 'role_button':
                    stages += ['0.000 87#%d candidate_role kind=3' % index,
                               '0.000 87#%d role_probe kind=3 root=role_label touch=UIButton attempt=1 first=matched b=UIButton t=UILabel read=1 barrier=nil' % index]
        if mode == 'role_button':
            stages += ['0.000 87#100 %s' % event for event in
                       ('touch_text_candidate', 'lifecycle_terminal state=failed', 'lifecycle_reset')]
        if mode == 'role_wrapped_button':
            stages += ['0.000 87#1 %s' % event for event in (
                'gesture_began', 'popup_present_requested', 'lifecycle_reset', 'candidate_role kind=4 owner=MMUIButton',
                *('candidate_revalidated phase=%s root=UITableViewCellConte hit=UITableViewCellConte drift=0' % phase
                  for phase in ('should_begin', 'began', 'present')))]
            stages += ['0.000 87#100 %s' % event for event in (
                'touch_text_candidate', 'candidate_role kind=4 owner=MMUIButton',
                'lifecycle_terminal state=failed', 'lifecycle_reset')]
        if mode == 'replaced_rule_edit':
            stages = ['0.000 87#1 %s' % event for event in (
                'touch_text_candidate', 'candidate_role kind=0', 'gesture_began',
                'candidate_revalidated phase=began', 'candidate_revalidated phase=present',
                'popup_present_requested', 'lifecycle_reset')]
        if mode == 'replaced_rule_restore':
            stages = ['0.000 87#1 %s' % event for event in (
                'touch_text_candidate', 'candidate_role kind=0', 'gesture_began',
                'candidate_revalidated phase=began', 'candidate_revalidated phase=present',
                'popup_present_requested', 'lifecycle_reset')]
        data[mode] = dict(role4_short_touch=dict(view_class='UITableViewCellContentView', phase=3, process_id=100, trace_id=100),
            rules=[dict(source='WeChatTextReplace 原词预填验证', replacement='BC')] if mode == 'replaced_rule_edit' else [],
            rules_before_edit=[dict(source='WeChatTextReplace 原词预填验证', replacement='B')] if mode in ('replaced_rule_edit', 'replaced_rule_restore') else [],
            effective_display_before_edit='B' if mode in ('replaced_rule_edit', 'replaced_rule_restore') else '',
            rule_count=1 if mode == 'replaced_rule_edit' else 0,
            effective_display='BC' if mode == 'replaced_rule_edit' else ('WeChatTextReplace 原词预填验证' if mode == 'replaced_rule_restore' else ''),
            edit_popup_title='编辑已有词句规则' if mode in ('replaced_rule_edit', 'replaced_rule_restore') else '',
            edit_popup_source='WeChatTextReplace 原词预填验证' if mode in ('replaced_rule_edit', 'replaced_rule_restore') else '',
            edit_popup_replacement='B' if mode in ('replaced_rule_edit', 'replaced_rule_restore') else '',
            edit_popup_actions=['取消', '恢复原文', '保存'] if mode in ('replaced_rule_edit', 'replaced_rule_restore') else [],
            diagnostic_stages=stages, mutations=mutations, process_id=100, release_events=release,
            case=mode, source='WeChatTextReplace 原词预填验证', scene_id='scene-test', main_thread=True,
            key_window=True, enabled=mode not in ('disabled', 'late_disabled'),
            diagnostic_enabled=mode != 'diagnostic_off',
            diagnostic_transitions=[dict(enabled=state, process_id=100) for state in
                ([False, True] if mode == 'diagnostic_reenabled' else [mode != 'diagnostic_off'])],
            gestures=[dict(**{'class': 'WeChatTextReplaceLongPressRecognizer'}, enabled=True, state=0, duration=0.50)],
            presented_class='UIAlertController', presented_title='添加词句规则', prefill='WeChatTextReplace 原词预填验证',
            button_action_count=1 if mode == 'role_button' else 0)
    return data


def write_reports(output, data):
    folder = output / 'WeChatTextReplace-host-diagnostics'
    folder.mkdir(exist_ok=True)
    for mode, record in data.items():
        (folder / ('WeChatTextReplaceE2E-' + mode + '.json')).write_text(json.dumps(record))


class E2EDiagnosticSchemaTests(unittest.TestCase):
    def test_e2e_deadline_covers_all_simulator_cases_and_cleans_timeout(self):
        runner = (ROOT / 'tests/e2e/WeChatTextReplaceE2ERunner.py').read_text()
        wrapper = (ROOT / 'tests/run_long_press_e2e_tests.sh').read_text()
        self.assertIn('DEADLINE = START + 900', runner)
        self.assertIn('deadline_seconds\'] = 900', runner)
        self.assertIn('except PermissionError:', runner)
        self.assertIn('ACTIVE.terminate()', runner)
        self.assertIn('Total 900s.', wrapper)
        mode_node = next(node.value for node in ast.parse(runner).body
                         if isinstance(node, ast.Assign)
                         and any(isinstance(target, ast.Name) and target.id == 'MODES' for target in node.targets))
        self.assertEqual(len(ast.literal_eval(mode_node)), 21)

    def test_host_reports_are_cleared_per_mode_before_snapshot(self):
        host = (ROOT / 'tests/e2e/WeChatTextReplaceE2EHost.m').read_text()
        start = host.index('- (void)scene:(UIScene *)scene willConnectToSession:')
        body = host[start:host.index('WeChatTextReplaceE2EReady', start)]
        self.assertIn('WeChatTextReplaceE2E-%@.json', body)
        self.assertIn('removeItemAtURL:', body)
        collect = RUNNER.read_text()
        collect = collect[collect.index('def collect_diagnostics():'):collect.index('def verify_trace_closure():')]
        self.assertIn('while time.monotonic() < deadline', collect)
        self.assertIn('budget=min(18.0', collect)
        self.assertNotIn('st_mtime', collect)
        self.assertIn('expected <= copied', collect)

    def test_host_comparison_flags_are_explicit_json_booleans(self):
        host = (ROOT / 'tests/e2e/WeChatTextReplaceE2EHost.m').read_text()
        for key in ('touch_still_original', 'hit_is_overlay', 'label_attached'):
            with self.subTest(key=key):
                self.assertRegex(host, r'@"' + key + r'": [^\n]+\? @YES : @NO,')
                self.assertNotRegex(host, r'@"' + key + r'": @\(')

    def test_real_verifier_accepts_boolean_fixture_and_rejects_integer_boxing(self):
        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory)
            check, modes = verifier(output)
            data = reports(modes)
            write_reports(output, data)
            check()
            cases = (('drift', 'touch_still_original', 1),
                     ('drift', 'hit_is_overlay', 1), ('late_remove', 'label_attached', 0))
            for mode, key, bad in cases:
                with self.subTest(mode=mode, key=key):
                    old = data[mode]['mutations'][0][key]
                    data[mode]['mutations'][0][key] = bad
                    write_reports(output, data)
                    with self.assertRaises(RuntimeError):
                        check()
                    data[mode]['mutations'][0][key] = old
            write_reports(output, data)
            check()

    def test_replacement_long_press_must_edit_one_existing_rule_in_place(self):
        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory)
            check, modes = verifier(output)
            data = reports(modes)
            write_reports(output, data)
            check()
            for mutation in (
                lambda r: r.update(rules=r['rules'] + [dict(source='B', replacement='C')], rule_count=2),
                lambda r: r.update(rules=[dict(source='A', replacement='C')]),
                lambda r: r.update(effective_display='B'),
                lambda r: r.update(edit_popup_title='添加词句规则'),
            ):
                broken = reports(modes)
                mutation(broken['replaced_rule_edit'])
                write_reports(output, broken)
                with self.assertRaises(RuntimeError):
                    check()

        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory)
            check, modes = verifier(output)
            for key, value in (('delay_seconds', 0.7), ('overlay_children', 1),
                               ('touch_still_original', False)):
                with self.subTest(key=key):
                    data = reports(modes)
                    data['drift']['mutations'][0][key] = value
                    write_reports(output, data)
                    with self.assertRaises(RuntimeError):
                        check()
            data = reports(modes)
            data['drift']['diagnostic_stages'] = [line for line in data['drift']['diagnostic_stages']
                if '87#3 popup_present_requested' not in line]
            write_reports(output, data)
            with self.assertRaises(RuntimeError):
                check()


if __name__ == '__main__':
    unittest.main()
