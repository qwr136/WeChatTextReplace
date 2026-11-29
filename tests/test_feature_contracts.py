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
        self.assertNotIn('@selector(viewDidAppear:)', source)
        self.assertNotIn('objc_getClassList', source)
        self.assertNotIn('wechattextreplace_originalViewDidAppear', source)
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
        start = source.index('static void wechattextreplace_drawTextInRect(')
        end = source.index('static char wechattextreplace_doubleTapDelegateKey', start)
        draw_hook = source[start:end]
        self.assertIn('wechattextreplace_isInternalView(label)', draw_hook)
        self.assertIn('[NSThread isMainThread]', draw_hook)
        self.assertIn('@try {', draw_hook)
        self.assertIn('@finally {', draw_hook)
        self.assertIn('label.attributedText = originalAttributed;', draw_hook)
        self.assertIn('label.text = originalText;', draw_hook)
        self.assertIn('wechattextreplace_originalDrawTextInRect', draw_hook)
        self.assertIn('method_setImplementation(drawMethod, (IMP)wechattextreplace_drawTextInRect)', source)
        self.assertNotIn('imp_implementationWithBlock', source)
        self.assertNotIn('objc_getClassList', source)

    def test_plugin_manager_opens_settings_home_with_rules_subpage(self):
        manager = (ROOT / 'Sources/WeChatTextReplacePluginManager.m').read_text(encoding='utf-8')
        settings = (ROOT / 'Sources/WeChatTextReplaceSettings.m').read_text(encoding='utf-8')
        editor = (ROOT / 'Sources/WeChatTextReplaceEditor.m').read_text(encoding='utf-8')
        entry = (ROOT / 'Sources/WeChatTextReplaceEntry.m').read_text(encoding='utf-8')
        self.assertIn('registerControllerWithTitle:version:controller:', manager)
        self.assertIn('WeChatTextReplaceSettingsController', manager)
        self.assertIn('wechattextreplace_version = @"0.6"', manager)
        self.assertIn('wechattextreplace_beginPluginManagerRegistration();', entry)
        self.assertIn('wechattextreplace_openRules', settings)
        self.assertIn('启用双击添加', settings)
        self.assertIn('启用图片替换', settings)
        self.assertIn('WeChatTextReplaceRulesController', settings)
        self.assertIn('@implementation WeChatTextReplaceRulesController', editor)
        self.assertIn('wechattextreplace_markInternalView(alert.view)', editor)

    def test_image_gif_long_press_menu_replacement_is_display_only(self):
        hooks = (ROOT / 'Sources/WeChatTextReplaceMediaHooks.m').read_text(encoding='utf-8')
        overlay = (ROOT / 'Sources/WeChatTextReplaceMediaOverlay.m').read_text(encoding='utf-8')
        store = (ROOT / 'Sources/WeChatTextReplaceMediaStore.m').read_text(encoding='utf-8')
        self.assertIn('filteredMenuItems:', hooks)
        self.assertIn('MMMenuItem', hooks)
        self.assertIn('initWithTitle:icon:target:action:', hooks)
        self.assertIn('wechattextreplace_mediaMethodMatches(method', hooks)
        self.assertIn('ImageMessageCellView', hooks)
        self.assertIn('EmoticonMessageCellView', hooks)
        self.assertIn('wechattextreplace_mediaMessageKey(', hooks)
        self.assertIn('m_uiMesLocalID', hooks)
        self.assertIn('m_nsFromUsr', hooks)
        self.assertIn('m_nsToUsr', hooks)
        self.assertIn('wechattextreplace_saveData:mediaData forKey:messageKey error:&saveError', hooks)
        self.assertIn('wechattextreplace_dataForKey:messageKey', hooks)
        self.assertIn('PHPickerViewController', hooks)
        self.assertIn('UTTypeGIF.identifier', hooks)
        self.assertIn('wechattextreplace_refreshMediaCell(cell)', hooks)
        self.assertIn('wechattextreplace_clearMediaOverlay(cell)', hooks)
        self.assertIn('userInteractionEnabled = NO', overlay)
        self.assertIn('wechattextreplace_messageKey', overlay)
        self.assertIn('CC_SHA256(bytes.bytes', store)
        self.assertNotRegex(hooks + store, r'(?i)sqlite|CMessageMgr|sendMessage|m_nsContent')

    def test_image_switch_controls_only_local_media_overlay(self):
        settings = (ROOT / 'Sources/WeChatTextReplaceSettings.m').read_text(encoding='utf-8')
        hooks = (ROOT / 'Sources/WeChatTextReplaceMediaHooks.m').read_text(encoding='utf-8')
        store = (ROOT / 'Sources/WeChatTextReplaceStore.m').read_text(encoding='utf-8')
        self.assertIn('wechattextreplace_setMediaEnabled:sender.isOn', settings)
        self.assertIn('wechattextreplace_mediaEnabled', hooks)
        self.assertIn('WeChatTextReplaceMediaEnabledDidChangeNotification', hooks)
        media_store = (ROOT / 'Sources/WeChatTextReplaceMediaStore.m').read_text(encoding='utf-8')
        self.assertIn('wechattextreplace_removeForKey:', media_store)
        self.assertIn('wechattextreplace_dataForKey:', media_store)
        self.assertIn('长按图片示例', settings)

    def test_image_menu_ABI_mismatch_is_safe_and_database_is_not_touched(self):
        media = (ROOT / 'Sources/WeChatTextReplaceMediaHooks.m').read_text(encoding='utf-8')
        start = media.index('static BOOL wechattextreplace_installDirectMediaSelector(')
        self.assertIn('return NO;', media[start:])
        self.assertIn('wechattextreplace_installDirectMediaSelector(baseCell, filterSelector', media)
        self.assertIn('wechattextreplace_installDirectMediaSelector(imageCell, layoutSelector', media)
        self.assertIn('wechattextreplace_installDirectMediaSelector(emoticonCell, layoutSelector', media)
        self.assertNotRegex(media, r'(?i)sqlite|CMessageMgr|sendMessage|updateMessage')

    def test_no_chat_bubble_subclass_scan_or_private_render_hook_remains(self):
        source = HOOKS.read_text(encoding='utf-8')
        self.assertNotIn('objc_getClassList', source)
        self.assertNotIn('imp_implementationWithBlock', source)
        self.assertNotIn('wechattextreplace_scanLoadedLabelSubclasses', source)
        self.assertNotIn('viewDidAppear:', source)

    def test_popup_switch_only_gates_quick_add_and_is_persistent(self):
        editor = EDITOR.read_text(encoding='utf-8')
        settings = (ROOT / 'Sources/WeChatTextReplaceSettings.m').read_text(encoding='utf-8')
        hooks = HOOKS.read_text(encoding='utf-8')
        store = STORE.read_text(encoding='utf-8')
        self.assertIn('wechattextreplace_quickAddEnabled', store)
        self.assertIn('wechattextreplace_quickAddEnabledDefaultsKey', store)
        self.assertIn('return value == nil ? YES : [value boolValue];', store)
        self.assertIn('wechattextreplace_rulesDefaultsKey', store)
        self.assertIn('wechattextreplace_setQuickAddEnabled:', store)
        self.assertIn('wechattextreplace_quickAddEnabled', settings)
        self.assertIn('wechattextreplace_setQuickAddEnabled:sender.isOn', settings)
        start = hooks.index('- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer shouldReceiveTouch:')
        end = hooks.index('- (void)wechattextreplace_handleDoubleTap:', start)
        self.assertIn('wechattextreplace_quickAddEnabled', hooks[start:end])
        draw_start = hooks.index('static void wechattextreplace_drawTextInRect(')
        draw_end = hooks.index('static char wechattextreplace_doubleTapDelegateKey', draw_start)
        self.assertNotIn('wechattextreplace_quickAddEnabled', hooks[draw_start:draw_end])
        self.assertIn('rightBarButtonItem = [[UIBarButtonItem alloc]', editor)
        self.assertNotIn('quickAddControl', editor)
        self.assertIn('initWithBarButtonSystemItem:UIBarButtonSystemItemAdd', editor)
        self.assertNotIn('quickAddSwitch.on =', editor)
        self.assertIn('wechattextreplace_version = @"0.6"', (ROOT / 'Sources/WeChatTextReplacePluginManager.m').read_text(encoding='utf-8'))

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
        self.assertEqual(manifest['version'], '0.6')


if __name__ == '__main__':
    unittest.main()
