"""Static source contracts for the independent diagnostic preference.

These tests inspect Objective-C source only: no Foundation/UIKit runtime,
NSUserDefaults integration, or device behaviour is claimed.
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
STORE = (ROOT / 'Sources/WeChatTextReplaceStore.m').read_text(encoding='utf-8')
HEADER = (ROOT / 'Sources/WeChatTextReplaceStore.h').read_text(encoding='utf-8')
SETTINGS = (ROOT / 'Sources/WeChatTextReplaceSettings.m').read_text(encoding='utf-8')
KEY = 'wechattextreplace_longPressDiagnosticEnabledDefaultsKey'
NOTICE = 'WeChatTextReplaceLongPressDiagnosticEnabledDidChangeNotification'
GETTER = 'wechattextreplace_longPressDiagnosticEnabled'
SETTER = 'wechattextreplace_setLongPressDiagnosticEnabled:'


def method(source, signature):
    """Return an implementation (not its interface declaration)."""
    start = source.index(signature + ' {')
    end = re.search(r'^}', source[start:], flags=re.MULTILINE)
    if end is None:
        raise AssertionError('unterminated method: ' + signature)
    return source[start:start + end.end()]


class DiagnosticPreferenceSourceContracts(unittest.TestCase):
    def test_public_api_and_dedicated_key_and_notification(self):
        self.assertIn('- (BOOL)' + GETTER + ';', HEADER)
        self.assertIn('- (void)' + SETTER + '(BOOL)enabled;', HEADER)
        self.assertIn('FOUNDATION_EXPORT NSNotificationName const ' + NOTICE + ';', HEADER)
        self.assertIn('NSNotificationName const ' + NOTICE +
                      ' = @"com.minis.wechattextreplace.long-press-diagnostic-enabled-changed";', STORE)
        self.assertIn(KEY + ' = @"com.minis.wechattextreplace.long-press-diagnostic-enabled";', STORE)

    def test_default_off_strict_number_is_lazily_cached_without_ui(self):
        getter = method(STORE, '- (BOOL)' + GETTER)
        load_guard = getter.index('if (!self.wechattextreplace_diagnosticPreferenceLoaded)')
        read = getter.index('objectForKey:' + KEY)
        strict = getter.index('[value isKindOfClass:NSNumber.class] && [value boolValue]')
        loaded = getter.index('self.wechattextreplace_diagnosticPreferenceLoaded = YES;')
        self.assertLess(load_guard, read)
        self.assertLess(read, strict)
        self.assertLess(strict, loaded)
        self.assertIn('@synchronized (self)', getter)
        self.assertIn('return self.wechattextreplace_cachedDiagnosticEnabled;', getter)
        self.assertEqual(getter.count('objectForKey:'), 1)
        for token in ('setBool:', 'setObject:', 'dispatch_', 'NSThread', 'UIKit', 'UIView',
                      'wechattextreplace_longPressAddEnabled', 'wechattextreplace_quickAddEnabled'):
            self.assertNotIn(token, getter)
        self.assertNotIn('registerDefaults:', STORE)
        self.assertNotIn(GETTER, method(STORE, '- (instancetype)init'))

    def test_setter_persists_on_main_thread_then_notifies_only_a_change(self):
        setter = method(STORE, '- (void)' + SETTER + '(BOOL)enabled')
        self.assertRegex(setter, r'if \(!\[NSThread isMainThread\]\) \{\s*'
                         r'dispatch_async\(dispatch_get_main_queue\(\), \^\{ '
                         r'\[self ' + SETTER + r'enabled\]; \}\);\s*return;\s*\}')
        self.assertIn('enabled = enabled ? YES : NO;', setter)
        self.assertIn('@synchronized (self)', setter)
        self.assertIn('previous = [self ' + GETTER + '];', setter)
        persist = setter.index('setBool:enabled forKey:' + KEY)
        cache = setter.index('self.wechattextreplace_cachedDiagnosticEnabled = enabled;')
        guard = setter.index('if (previous != enabled)')
        notice = setter.index('postNotificationName:' + NOTICE + ' object:self')
        self.assertLess(persist, cache)
        self.assertLess(cache, guard)
        self.assertLess(guard, notice)
        self.assertEqual(setter.count('postNotificationName:'), 1)
        for token in ('setLongPressAddEnabled:', 'setQuickAddEnabled:', 'removeObjectForKey:',
                      'wechattextreplace_longPressDiagnosticDefaultsKey', 'wechattextreplace_rulesDefaultsKey'):
            self.assertNotIn(token, setter)

    def test_disabled_record_exits_before_preparing_or_reading_log(self):
        record = method(STORE, '- (void)wechattextreplace_recordLongPressDiagnosticStage:(NSString *)stage')
        self.assertRegex(record, r'\{\s*if \(!\[self ' + GETTER + r'\]\) return;')
        fast_guard = record.index('if (![self ' + GETTER + ']) return;')
        for token in ('stage.length', 'NSUserDefaults', 'objectForKey:', 'stringWithFormat:', 'setObject:'):
            self.assertLess(fast_guard, record.index(token))
        lock = record.index('@synchronized (self)')
        recheck = record.index('if (!self.wechattextreplace_cachedDiagnosticEnabled) return;')
        self.assertLess(lock, recheck)
        self.assertLess(recheck, record.index('objectForKey:'))
        self.assertIn('stage.length > 224', record)
        self.assertIn('stages.count > 96', record)
        self.assertIn('stages.count - 96', record)

    def test_history_stays_readable_when_disabled_without_automatic_clear(self):
        history = method(STORE, '- (NSArray<NSString *> *)wechattextreplace_longPressDiagnosticStages')
        self.assertIn('objectForKey:wechattextreplace_longPressDiagnosticDefaultsKey', history)
        self.assertNotIn(GETTER, history)
        self.assertNotIn('setObject:', history)
        self.assertNotIn('removeObjectForKey:', STORE)
        self.assertIn('com.minis.wechattextreplace.long-press-diagnostic-stages', STORE)

    def test_existing_feature_preferences_keep_their_storage_contract(self):
        for name, value in (('rules', 'rules'), ('quickAddEnabled', 'quick-add-enabled'),
                            ('longPressAddEnabled', 'long-press-add-enabled')):
            self.assertIn('wechattextreplace_' + name + 'DefaultsKey = @"com.minis.wechattextreplace.'
                          + value + '";', STORE)
        quick = method(STORE, '- (BOOL)wechattextreplace_quickAddEnabled')
        long_press = method(STORE, '- (BOOL)wechattextreplace_longPressAddEnabled')
        self.assertIn('return value == nil ? YES : [value boolValue];', quick)
        self.assertIn('return [value isKindOfClass:NSNumber.class] && [value boolValue];', long_press)
        for signature in ('- (BOOL)wechattextreplace_quickAddEnabled',
                          '- (void)wechattextreplace_setQuickAddEnabled:(BOOL)enabled',
                          '- (BOOL)wechattextreplace_longPressAddEnabled',
                          '- (void)wechattextreplace_setLongPressAddEnabled:(BOOL)enabled'):
            self.assertNotIn('Diagnostic', method(STORE, signature))

    def test_switch_is_independent_and_displays_current_state(self):
        cell = method(SETTINGS, '- (UITableViewCell *)tableView:(UITableView *)tableView '
                      'cellForRowAtIndexPath:(NSIndexPath *)indexPath')
        diagnostic = cell[cell.index('} else if (indexPath.section == 1 && indexPath.row == 1)'):]
        self.assertIn('@"启用诊断日志"', diagnostic)
        self.assertIn(GETTER, diagnostic)
        self.assertIn('toggle.on = enabled;', diagnostic)
        self.assertIn('toggle.tag = wechattextreplace_diagnosticSwitchTag;', diagnostic)
        for text in ('已开启', '已关闭（默认）', '不影响长按添加', '历史记录保留', '不含文字或聊天内容'):
            self.assertIn(text, diagnostic)
        changed = method(SETTINGS, '- (void)wechattextreplace_switchChanged:(UISwitch *)sender')
        branch = changed[changed.index('} else if (sender.tag == wechattextreplace_diagnosticSwitchTag)'):]
        self.assertIn(SETTER + 'sender.isOn', branch)
        self.assertIn('[self.tableView reloadData]', branch)
        self.assertNotIn('setLongPressAddEnabled:', branch)
        self.assertNotIn('setQuickAddEnabled:', branch)

    def test_empty_disabled_copy_explains_enable_first_without_touching_clipboard(self):
        copy = method(SETTINGS, '- (void)wechattextreplace_copyLongPressDiagnostic')
        guard = copy.index('if (stages.count == 0 && ![store ' + GETTER + '])')
        early_return = copy.index('return;', guard)
        self.assertIn('请先开启「启用诊断日志」', copy[guard:early_return])
        self.assertIn('不会启用或关闭长按添加', copy[guard:early_return])
        self.assertIn('presentViewController:', copy[guard:early_return])
        self.assertLess(early_return, copy.index('UIPasteboard.generalPasteboard.string = diagnostic;'))
        self.assertIn('[stages componentsJoinedByString:@"\\n"]', copy)
        self.assertIn('复制长按诊断', SETTINGS)
        selection = method(SETTINGS, '- (void)tableView:(UITableView *)tableView '
                           'didSelectRowAtIndexPath:(NSIndexPath *)indexPath')
        self.assertRegex(selection, r'indexPath.section == 1 && indexPath.row == 2\) \{\s*'
                         r'\[self wechattextreplace_copyLongPressDiagnostic\];')


if __name__ == '__main__':
    unittest.main()
