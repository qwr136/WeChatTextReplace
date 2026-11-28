"""Static contracts for the display-only WeChat implementation; no runtime is simulated."""

import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
HOOKS = ROOT / 'Sources/WeChatTextReplaceHooks.m'
EDITOR = ROOT / 'Sources/WeChatTextReplaceEditor.m'
STORE = ROOT / 'Sources/WeChatTextReplaceStore.m'


class DisplayOnlyContracts(unittest.TestCase):
    def test_only_public_uikit_draw_and_lifecycle_methods_are_hooked(self):
        source = HOOKS.read_text(encoding='utf-8')
        self.assertIn('@selector(drawTextInRect:)', source)
        self.assertIn('@selector(viewDidAppear:)', source)
        self.assertIn('wechattextreplace_methodIsDirectlyDeclared', source)
        self.assertIn('wechattextreplace_methodHasSignature', source)
        self.assertNotIn('CMessageMgr', source)
        self.assertNotIn('sendMessage', source)
        self.assertNotIn('UITextView', source)

    def test_draw_replacement_is_temporary_and_restored(self):
        source = HOOKS.read_text(encoding='utf-8')
        start = source.index('static void wechattextreplace_drawTextInRect(')
        end = source.index('static void wechattextreplace_viewDidAppear(', start)
        draw_hook = source[start:end]
        self.assertIn('wechattextreplace_isInternalView(label)', draw_hook)
        self.assertIn('[NSThread isMainThread]', draw_hook)
        self.assertIn('@try {', draw_hook)
        self.assertIn('@finally {', draw_hook)
        self.assertIn('label.attributedText = originalAttributed;', draw_hook)
        self.assertIn('label.text = originalText;', draw_hook)
        self.assertIn('wechattextreplace_originalDrawTextInRect', draw_hook)

    def test_settings_entry_and_editor_use_plugin_namespaced_action(self):
        hooks = HOOKS.read_text(encoding='utf-8')
        editor = EDITOR.read_text(encoding='utf-8')
        self.assertIn('wechattextreplace_isSettingsController(controller)', hooks)
        self.assertIn('@selector(wechattextreplace_openRuleEditor:)', hooks)
        self.assertIn('- (void)wechattextreplace_openRuleEditor:', editor)
        self.assertIn('wechattextreplace_editRuleAtIndex:', editor)
        self.assertIn('wechattextreplace_markInternalView(alert.view)', editor)

    def test_both_runtime_hook_abi_checks_are_present(self):
        source = HOOKS.read_text(encoding='utf-8')
        self.assertIn('!wechattextreplace_methodHasSignature(drawMethod, @encode(void), drawArguments, 3)', source)
        self.assertIn('!wechattextreplace_methodHasSignature(appearMethod, @encode(void), appearArguments, 3)', source)
        self.assertIn('@encode(CGRect)', source)
        self.assertIn('@encode(BOOL)', source)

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
        self.assertEqual(manifest['bundle'], 'com.tencent.xin')
        self.assertEqual(manifest['package'], 'com.minis.wechattextreplace')


if __name__ == '__main__':
    unittest.main()
