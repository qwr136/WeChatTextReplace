"""Static contracts for the display-only WeChat implementation; no runtime is simulated."""

import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
HOOKS = ROOT / 'Sources/WeChatTextReplaceHooks.m'
LONG_PRESS = ROOT / 'Sources/WeChatTextReplaceLongPress.m'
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
        self.assertIn('wechattextreplace_version = @"0.87"', manager)
        self.assertIn('wechattextreplace_beginPluginManagerRegistration();', entry)
        self.assertIn('wechattextreplace_openRules', settings)
        self.assertIn('启用双击添加', settings)
        self.assertIn('启用长按添加', settings)
        self.assertIn('wechattextreplace_longPressAddEnabled', settings)
        self.assertIn('WeChatTextReplaceRulesController', settings)
        self.assertIn('@implementation WeChatTextReplaceRulesController', editor)
        self.assertIn('wechattextreplace_markInternalView(alert.view)', editor)

    def test_long_press_add_prefills_only_safe_interface_label(self):
        long_press = LONG_PRESS.read_text(encoding='utf-8')
        settings = (ROOT / 'Sources/WeChatTextReplaceSettings.m').read_text(encoding='utf-8')
        store = STORE.read_text(encoding='utf-8')
        editor = EDITOR.read_text(encoding='utf-8')
        entry = (ROOT / 'Sources/WeChatTextReplaceEntry.m').read_text(encoding='utf-8')
        self.assertIn('minimumPressDuration = 0.50', long_press)
        self.assertIn('recognizer.cancelsTouchesInView = NO', long_press)
        self.assertIn('shouldRequireFailureOfGestureRecognizer:', long_press)
        self.assertIn('requireGestureRecognizerToFail:gestureRecognizer', long_press)
        self.assertIn('shouldRecognizeSimultaneouslyWithGestureRecognizer:', long_press)
        self.assertIn('wechattextreplace_findTextLabelInViewAudited(touch.view, point, audit)', long_press)
        self.assertIn('wechattextreplace_findTextLabelInViewAudited(label, point, audit)', long_press)
        self.assertNotIn('wechattextreplace_findTextLabelInViewAudited(hitView, point, audit)', long_press)
        self.assertNotIn('wechattextreplace_findTextLabelInView(window, point)', long_press)
        self.assertNotIn('textRectForBounds:label.bounds', long_press)
        self.assertIn('touch.window != gestureWindow', long_press)
        self.assertIn('[label pointInside:localPoint', long_press)
        self.assertIn('label.attributedText != nil ? label.attributedText.string : label.text', long_press)
        self.assertNotIn('label.attributedText != nil ||', long_press)
        self.assertNotIn('label.numberOfLines != 1', long_press)
        self.assertIn('if (label != nil) return label;', long_press)
        self.assertIn('UIImageView.class', long_press)
        self.assertNotIn('pointInside:childPoint', long_press)
        self.assertIn('filter_chat_context', long_press)
        self.assertIn('wechattextreplace_hitSummary(audit)', long_press)
        self.assertIn('wechattextreplace_traceEvent(traceID, @"touch_text_candidate")', long_press)
        self.assertNotIn('label_eligible_', long_press)
        self.assertNotIn('wechattextreplace_traceViewTree', long_press)
        self.assertIn('@"messagecell"', long_press)
        self.assertIn('@"basemsgcontent"', long_press)
        self.assertIn('wechattextreplace_longPressAddEnabled', long_press)
        self.assertIn('wechattextreplace_installLongPressGestures();', entry)
        self.assertIn('wechattextreplace_setLongPressAddEnabled:sender.isOn', settings)
        self.assertIn('return [value isKindOfClass:NSNumber.class] && [value boolValue];', store)
        self.assertIn('field.text = originalText;', editor)
        self.assertIn('wechattextreplace_presentQuickAddRuleFrom:presenter', long_press)
        self.assertIn('wechattextreplace_matchedRulesForString:candidate.wechattextreplace_text', long_press)
        self.assertIn('matchedRules:candidate.wechattextreplace_matchedRules', long_press)
        self.assertIn('wechattextreplace_presentExistingRuleEditor', editor)
        self.assertIn('wechattextreplace_ruleIndex(updated, expectedSource, expectedReplacement)', editor)
        self.assertIn('不会新增替换链', editor)
        self.assertIn('wechattextreplace_matchedRulesForString', (ROOT / 'Sources/WeChatTextReplaceRules.m').read_text())
        self.assertIn('wechattextreplace_presentExistingRuleEditor', editor)
        self.assertNotIn('wechattextreplace_presentQuickAddRuleFrom:controller', long_press)
        self.assertFalse(any((ROOT / 'Sources' / name).exists() for name in (
            'WeChatTextReplaceMediaHooks.m', 'WeChatTextReplaceMediaStore.m',
            'WeChatTextReplaceMediaDecoder.m', 'WeChatTextReplaceMediaOverlay.m')))

    def test_long_press_obstruction_requires_geometry_and_propagates(self):
        source = LONG_PRESS.read_text(encoding='utf-8')
        self.assertIn('BOOL coversPoint = CGRectContainsPoint(view.bounds, localPoint)', source)
        self.assertIn('*blocked = coversPoint &&', source)
        self.assertIn('if (childBlocked)', source)
        self.assertIn('CGRectContainsPoint(ancestor.bounds, ancestorPoint)', source)
        self.assertIn('NSUInteger budget = 512', source)
        self.assertIn('depth > 64', source)
        workflow = (ROOT / '.github/workflows/build.yml').read_text(encoding='utf-8')
        self.assertIn('sh tests/run_long_press_uikit_tests.sh', workflow)
        self.assertTrue((ROOT / 'tests/WeChatTextReplaceLongPressUIKitTests.m').is_file())
        self.assertTrue((ROOT / 'tests/run_long_press_uikit_tests.sh').is_file())

    def test_empty_images_and_correlated_lifecycle_are_bounded(self):
        code = LONG_PRESS.read_text()
        recognizer = (ROOT / 'Sources/WeChatTextReplaceLongPressRecognizer.m').read_text()
        for token in ('object_getClass(image) != UIImageView.class', 'image.highlightedImage != nil',
                      'image.animationImages.count > 0', 'image.highlightedAnimationImages.count > 0',
                      'layer.sublayers.count > 0', 'layer.contents != nil', 'layer.borderWidth > 0',
                      'layer.shadowOpacity > 0', 'wechattextreplace_imageViewIsEmptyPlaceholder'):
            self.assertIn(token, code)
        for method in ('touchesBegan', 'touchesMoved', 'touchesEnded', 'touchesCancelled'):
            self.assertEqual(recognizer.count('[super ' + method + ':touches withEvent:event]'), 1)
        self.assertEqual(recognizer.count('[super reset]'), 1)
        self.assertEqual(recognizer.count('[super setState:state]'), 1)
        self.assertIn('systemUptime', recognizer)
        self.assertIn('reserved ? 8U : 6U', recognizer)
        self.assertIn('reset_before_super', recognizer)
        self.assertNotIn('self.state =', recognizer)
        self.assertIn('stages.count > 96', STORE.read_text())
        self.assertIn('stage.length > 224', STORE.read_text())
        self.assertIn('sh tests/run_long_press_e2e_tests.sh', (ROOT / '.github/workflows/build.yml').read_text())

    def test_bound_candidate_survives_hit_drift_but_not_stale_identity(self):
        source = LONG_PRESS.read_text()
        header = (ROOT / 'Sources/WeChatTextReplaceLongPressRecognizer.h').read_text()
        recognizer = (ROOT / 'Sources/WeChatTextReplaceLongPressRecognizer.m').read_text()
        for field in ('label', 'root', 'window', 'presenter', 'labelParent', 'rootParent'):
            self.assertRegex(header, r'\(nonatomic, weak, nullable\)[^;]+wechattextreplace_' + field + r';')
        self.assertIn('if (tracing.wechattextreplace_candidate == nil)', source)
        self.assertIn('recognizer.wechattextreplace_candidate != candidate', source)
        self.assertIn('recognizer.wechattextreplace_traceID != traceID', source)
        self.assertIn('isEqualToString:candidate.wechattextreplace_text', source)
        self.assertIn('isDescendantOfView:root', source)
        self.assertIn('candidate.wechattextreplace_requested = YES', source)
        self.assertIn('for (UIView *front in label.subviews.reverseObjectEnumerator)', source)
        self.assertIn('if (child != nil || blocked)', source)
        self.assertIn('wechattextreplace_labelChildrenAreClear(label, point, audit)', source)
        self.assertIn('wechattextreplace_revalidateCandidate(tracing, candidate, currentPoint, @"present")', source)
        self.assertIn('_wechattextreplace_candidate = nil;', recognizer)
        self.assertNotIn('wechattextreplace_findTextLabelInViewAudited(hitView, point, audit)', source)
        self.assertNotIn('allowableMovement =', source)

    def test_same_callback_presentation_and_exact_name_roles(self):
        source = LONG_PRESS.read_text()
        start = source.index('- (void)wechattextreplace_handleLongPress:', source.index('@implementation WeChatTextReplaceLongPressDelegate'))
        handler = source[start:source.index('\n@end', start)]
        self.assertNotIn('dispatch_async', handler)
        self.assertIn('!recognizer.enabled', handler)
        self.assertIn('wechattextreplace_revalidateCandidate(tracing, candidate, currentPoint, @"present")', handler)
        self.assertIn('candidate.wechattextreplace_requested = YES', handler)
        self.assertIn('bar.topItem.titleView', source)
        self.assertIn('class_copyIvarList(declaringClass', source)
        self.assertIn('object_getIvar(owner, selected)', source)
        self.assertIn('"m_chatRoomNameLabel"', source)
        self.assertIn('"m_contentView"', source)
        self.assertIn('[label isDescendantOfView:body]', source)
        self.assertIn('role.wechattextreplace_identity != candidate.wechattextreplace_roleIdentity', source)
        self.assertIn('audit.wechattextreplace_role.wechattextreplace_label == label', source)
        self.assertIn('wechattextreplace_roleAllowsChatContext(audit.wechattextreplace_role)', source)
        self.assertNotIn('valueForKey:', source)

    def test_restore_original_removes_only_the_exact_bound_rule(self):
        editor = EDITOR.read_text(encoding='utf-8')
        start = editor.index('actionWithTitle:@"恢复原文"')
        end = editor.index('actionWithTitle:@"保存"', start)
        restore = editor[start:end]
        self.assertIn('wechattextreplace_ruleIndex(updated, expectedSource, expectedReplacement)', restore)
        self.assertIn('removeObjectAtIndex:(NSUInteger)index', restore)
        self.assertIn('wechattextreplace_saveRules:updated', restore)
        self.assertIn('原规则已变化或删除', restore)
        self.assertNotIn('saveRules:@[]', restore)
        self.assertIn('wechattextreplace_refreshVisibleLabels()', restore)

    def test_rule_editor_uses_native_action_dividers_and_focuses_replacement_field(self):
        editor = EDITOR.read_text(encoding='utf-8')
        start = editor.index('static void wechattextreplace_presentExistingRuleEditor')
        end = editor.index('@implementation WeChatTextReplaceRulesController', start)
        existing = editor[start:end]
        self.assertIn('addAction:[UIAlertAction actionWithTitle:@"恢复原文" style:UIAlertActionStyleDestructive', existing)
        self.assertIn('addAction:[UIAlertAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault', existing)
        self.assertIn('addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel', existing)
        self.assertNotIn('rightView', existing)
        self.assertEqual(existing.count('addAction:'), 3)
        self.assertIn('wechattextreplace_focusReplacementField(alert)', existing)
        focus = editor[editor.index('static void wechattextreplace_focusReplacementField'):start]
        self.assertIn('becomeFirstResponder', focus)
        self.assertIn('field.endOfDocument', focus)
        self.assertIn('selectedTextRange', focus)
        tests = (ROOT / 'tests/e2e/WeChatTextReplaceLongPressE2ETests.m').read_text()
        block = tests[tests.index('testWeChatTextReplaceLongPressOnReplacementEditsExistingRuleWithoutCascade'):tests.index('testWeChatTextReplaceLongPressEditorCanRestoreOriginalWithoutSettingsPage')]
        self.assertNotIn('[replacement tap]', block)
        self.assertIn('typeText:', block)

    def test_long_press_disabled_by_default_and_independent_from_double_tap(self):
        store = STORE.read_text(encoding='utf-8')
        settings = (ROOT / 'Sources/WeChatTextReplaceSettings.m').read_text(encoding='utf-8')
        hooks = HOOKS.read_text(encoding='utf-8')
        long_press = LONG_PRESS.read_text(encoding='utf-8')
        self.assertIn('com.minis.wechattextreplace.long-press-add-enabled', store)
        self.assertIn('com.minis.wechattextreplace.quick-add-enabled', store)
        self.assertIn('wechattextreplace_longPressAddEnabled', settings)
        self.assertIn('wechattextreplace_quickAddEnabled', settings)
        self.assertIn('wechattextreplace_quickAddEnabled', hooks)
        self.assertIn('wechattextreplace_longPressAddEnabled', long_press)
        self.assertIn('com.minis.wechattextreplace.long-press-diagnostic-stages', store)
        self.assertIn('wechattextreplace_recordLongPressDiagnosticStage:', store)
        self.assertIn('wechattextreplace_longPressDiagnosticStages', store)
        self.assertIn('wechattextreplace_longPressDiagnosticStages', settings)
        self.assertNotIn('WeChatTextReplace-longpress.log', long_press)
        self.assertIn('gesture_began', long_press)
        self.assertIn('gesture_label_matched', long_press)
        self.assertIn('popup_present_requested', long_press)
        self.assertIn('复制长按诊断', settings)
        self.assertIn('UIPasteboard.generalPasteboard.string = diagnostic', settings)
        self.assertNotRegex(settings + long_press, r'(?i)PHPicker|ImageIO|GIF|MediaHooks|MediaStore')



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
        self.assertIn('wechattextreplace_version = @"0.87"', (ROOT / 'Sources/WeChatTextReplacePluginManager.m').read_text(encoding='utf-8'))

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
        self.assertEqual(manifest['version'], '0.87')


if __name__ == '__main__':
    unittest.main()
