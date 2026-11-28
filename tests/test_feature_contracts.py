"""Static contracts for the display-only WeChat implementation; no runtime is simulated."""

import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
HOOKS = ROOT / 'Sources/WeChatTextReplaceHooks.m'
EDITOR = ROOT / 'Sources/WeChatTextReplaceEditor.m'
STORE = ROOT / 'Sources/WeChatTextReplaceStore.m'


class DisplayOnlyContracts(unittest.TestCase):
    def test_only_label_draw_hook_and_plugin_manager_api_are_used(self):
        source = HOOKS.read_text(encoding='utf-8')
        manager = (ROOT / 'Sources/WeChatTextReplacePluginManager.m').read_text(encoding='utf-8')
        self.assertIn('@selector(drawTextInRect:)', source)
        self.assertIn('@selector(viewDidAppear:)', source)
        self.assertIn('wechattextreplace_scanLoadedLabelSubclasses(NO)', source)
        self.assertIn('wechattextreplace_originalViewDidAppear', source)
        self.assertNotIn('rightBarButtonItems', source)
        self.assertNotIn('CMessageMgr', source)
        self.assertNotIn('sendMessage', source)
        self.assertNotIn('UITextView', source)
        self.assertIn('WCPluginsMgr', manager)
        self.assertIn('registerControllerWithTitle:version:controller:', manager)
        self.assertNotIn('registerSwitchWithTitle:', manager)

    def test_double_tap_is_installed_for_windows_and_preserves_touches(self):
        hooks = HOOKS.read_text(encoding='utf-8')
        entry = (ROOT / 'Sources/WeChatTextReplaceEntry.m').read_text(encoding='utf-8')
        self.assertIn('recognizer.numberOfTapsRequired = 2', hooks)
        self.assertIn('recognizer.cancelsTouchesInView = NO', hooks)
        self.assertIn('return YES;', hooks[hooks.index('shouldRecognizeSimultaneouslyWithGestureRecognizer:'):hooks.index('- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer shouldReceiveTouch:')])
        self.assertIn('UIWindowDidBecomeVisibleNotification', hooks)
        self.assertIn('UIApplicationDidBecomeActiveNotification', hooks)
        self.assertIn('wechattextreplace_installDoubleTapGestures();', entry)
        self.assertIn('wechattextreplace_isInternalView(touch.view)', hooks)
        self.assertIn('[window hitTest:[recognizer locationInView:window] withEvent:nil]', hooks)
        self.assertIn('responder.nextResponder', hooks)

    def test_double_tap_quick_add_changes_only_rules_not_chat_database(self):
        hooks = HOOKS.read_text(encoding='utf-8')
        editor = EDITOR.read_text(encoding='utf-8')
        self.assertIn('wechattextreplace_presentQuickAddRuleFrom:controller', hooks)
        self.assertIn('@"添加词句规则"', editor)
        self.assertIn('@"原词"', editor)
        self.assertIn('@"替换词（可留空删除命中词）"', editor)
        self.assertIn('[store wechattextreplace_saveRules:updated]', editor)
        self.assertNotRegex(editor, r'(?i)sqlite|NSPersistent|CMessageMgr|sendMessage')

    def test_draw_replacement_is_temporary_and_restored(self):
        source = HOOKS.read_text(encoding='utf-8')
        start = source.index('static void wechattextreplace_drawLabelWithOriginal(')
        end = source.index('static void wechattextreplace_viewDidAppear(', start)
        draw_hook = source[start:end]
        self.assertIn('wechattextreplace_isInternalView(label)', draw_hook)
        self.assertIn('[NSThread isMainThread]', draw_hook)
        self.assertIn('@try {', draw_hook)
        self.assertIn('@finally {', draw_hook)
        self.assertIn('label.attributedText = originalAttributed;', draw_hook)
        self.assertIn('label.text = originalText;', draw_hook)
        self.assertIn('imp_implementationWithBlock(^(__unsafe_unretained UILabel *label, CGRect rect)', source)
        self.assertIn('IMP originalImplementation = method_getImplementation(drawMethod)', source)
        self.assertIn('wechattextreplace_drawLabelWithOriginal(label, @selector(drawTextInRect:), rect', source)
        self.assertIn('objc_getClassList(classes, capacity)', source)
        self.assertIn('BOOL classListStable = NO', source)
        self.assertIn('if (!classListStable || classCount > capacity)', source)
        self.assertIn('wechattextreplace_isLabelSubclass(cls)', source)

    def test_plugin_manager_opens_namespaced_editor_controller(self):
        manager = (ROOT / 'Sources/WeChatTextReplacePluginManager.m').read_text(encoding='utf-8')
        editor = (ROOT / 'Sources/WeChatTextReplaceEditor.m').read_text(encoding='utf-8')
        entry = (ROOT / 'Sources/WeChatTextReplaceEntry.m').read_text(encoding='utf-8')
        self.assertIn('registerControllerWithTitle:version:controller:', manager)
        self.assertIn('WCPluginsMgr', manager)
        self.assertIn('WeChatTextReplaceEditorController', manager)
        self.assertIn('registerPluginControllerNow', manager)
        self.assertIn('wechattextreplace_beginPluginManagerRegistration();', entry)
        self.assertIn('@implementation WeChatTextReplaceEditorController', editor)
        self.assertIn('wechattextreplace_markInternalView(alert.view)', editor)

    def test_label_subclass_draw_overrides_are_hooked_when_abi_matches(self):
        source = HOOKS.read_text(encoding='utf-8')
        self.assertIn('objc_getClassList(classes, capacity)', source)
        self.assertIn('BOOL classListStable = NO', source)
        self.assertIn('if (!classListStable || classCount > capacity)', source)
        self.assertIn('wechattextreplace_isLabelSubclass(cls)', source)
        self.assertIn('wechattextreplace_installDrawHookForClass(UILabel.class, YES)', source)
        self.assertIn('IMP originalImplementation = method_getImplementation(drawMethod)', source)
        self.assertIn('imp_implementationWithBlock(^(__unsafe_unretained UILabel *label, CGRect rect)', source)
        self.assertIn('wechattextreplace_drawLabelWithOriginal(label, @selector(drawTextInRect:), rect', source)
        self.assertIn('wechattextreplace_hookedLabelClasses', source)

    def test_popup_switch_only_gates_quick_add_and_is_persistent(self):
        editor = EDITOR.read_text(encoding='utf-8')
        hooks = HOOKS.read_text(encoding='utf-8')
        store = STORE.read_text(encoding='utf-8')
        self.assertIn('wechattextreplace_quickAddEnabled', store)
        self.assertIn('wechattextreplace_quickAddEnabledDefaultsKey', store)
        self.assertIn('return value == nil ? YES : [value boolValue];', store)
        self.assertIn('wechattextreplace_rulesDefaultsKey', store)
        self.assertIn('wechattextreplace_setQuickAddEnabled:', store)
        self.assertIn('quickAddSwitch.on = [[WeChatTextReplaceStore wechattextreplace_sharedStore] wechattextreplace_quickAddEnabled]', editor)
        self.assertIn('wechattextreplace_setQuickAddEnabled:sender.isOn', editor)
        start = hooks.index('- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer shouldReceiveTouch:')
        end = hooks.index('- (void)wechattextreplace_handleDoubleTap:', start)
        self.assertIn('wechattextreplace_quickAddEnabled', hooks[start:end])
        draw_start = hooks.index('static void wechattextreplace_drawLabelWithOriginal(')
        draw_end = hooks.index('static void wechattextreplace_viewDidAppear(', draw_start)
        self.assertNotIn('wechattextreplace_quickAddEnabled', hooks[draw_start:draw_end])
        self.assertIn('rightBarButtonItem = [[UIBarButtonItem alloc] initWithCustomView:quickAddControl]', editor)
        self.assertIn('initWithArrangedSubviews:@[addRuleButton, quickAddLabel, quickAddSwitch]', editor)
        self.assertIn('setImage:[UIImage systemImageNamed:@"plus"]', editor)
        self.assertIn('wechattextreplace_version = @"0.4"', (ROOT / 'Sources/WeChatTextReplacePluginManager.m').read_text(encoding='utf-8'))

    def test_runtime_label_draw_abi_guard_is_present(self):
        source = HOOKS.read_text(encoding='utf-8')
        self.assertIn('!wechattextreplace_methodHasSignature(drawMethod, @encode(void), drawArguments, 3)', source)
        self.assertIn('@encode(CGRect)', source)
        self.assertIn('method_copyArgumentType(method, index)', source)

    def test_save_alert_uses_weak_reference_without_cycle(self):
        source = EDITOR.read_text(encoding='utf-8')
        self.assertIn('__weak UIAlertController *weakAlert = alert;', source)
        start = source.index('handler:^(__unused UIAlertAction *action) {')
        end = source.index('}]];', start)
        handler = source[start:end]
        self.assertIn('UIAlertController *strongAlert = weakAlert;', handler)
        self.assertNotIn('alert.', handler)

    def test_rule_store_is_bounded_and_rejects_duplicate_sources(self):
        source = STORE.read_text(encoding='utf-8')
        self.assertIn('wechattextreplace_maximumRuleCount = 100', source)
        self.assertIn('wechattextreplace_maximumTermLength = 256', source)
        self.assertIn('[sources containsObject:source]', source)
        self.assertIn('NSUserDefaults standardUserDefaults', source)

    def test_manifest_remains_single_app_trollfools_target(self):
        manifest = json.loads((ROOT / 'tweak.json').read_text(encoding='utf-8'))
        self.assertEqual(manifest['scheme'], 'trollfools')
        self.assertEqual(manifest['target_type'], 'dylib')
        self.assertEqual(manifest['bundle'], 'com.tencent.wx')
        self.assertEqual(manifest['compatible_bundles'], ['com.tencent.xin'])
        self.assertEqual(manifest['version'], '0.4')


if __name__ == '__main__':
    unittest.main()
