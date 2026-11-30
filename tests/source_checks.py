"""Pure static TrollFools generator checks; imports no project scripts."""

import ast
import re
from pathlib import Path


def require(condition, message):
    if not condition:
        raise ValueError(message)


def literal_assignments(tree, names):
    values = {}
    for node in tree.body:
        if not isinstance(node, ast.Assign) or len(node.targets) != 1:
            continue
        target = node.targets[0]
        if isinstance(target, ast.Name) and target.id in names:
            require(target.id not in values, 'duplicate builder setting: ' + target.id)
            values[target.id] = ast.literal_eval(node.value)
    return values


def check_builder(project, name, domain, minimum, sdk):
    builder = ast.parse((project / 'scripts/build_dylib.py').read_text(encoding='utf-8'))
    entry = 'Sources/' + name + 'Entry.m'
    values = literal_assignments(builder, {'NAME', 'IDENTIFIER', 'TARGET', 'SDK_DIR', 'SOURCE_FILES'})
    for key, value in {'NAME': name, 'IDENTIFIER': domain, 'TARGET': 'arm64-apple-ios' + minimum,
                       'SDK_DIR': 'iPhoneOS' + sdk + '.sdk'}.items():
        require(values.get(key) == value, 'builder %s differs from manifest' % key)
    inputs = values.get('SOURCE_FILES')
    required_sources = ('Sources/' + name + 'Rules.m', 'Sources/' + name + 'Store.m',
                       'Sources/' + name + 'Editor.m', 'Sources/' + name + 'Settings.m',
                       'Sources/' + name + 'Hooks.m', 'Sources/' + name + 'PluginManager.m',
                       'Sources/' + name + 'LongPress.m', 'Sources/' + name + 'LongPressRecognizer.m')
    require(isinstance(inputs, (tuple, list)) and entry in inputs, 'builder lacks compileable named entry source')
    require(all(path in inputs for path in required_sources), 'builder omits a required rule, store, editor, hook or manager source')
    for path in inputs:
        require(isinstance(path, str) and re.fullmatch(r'Sources/' + re.escape(name) + r'[A-Za-z0-9]*\.(?:m|mm|c|cc|cpp)', path),
                'non-namespaced compiled source: ' + repr(path))
        file = project / path
        require(file.is_file() and not file.is_symlink() and file.stat().st_size > 0, 'missing or empty compiled source: ' + path)
        code = strip_comments(file.read_text(encoding='utf-8'))
        require(code.strip(), 'compiled source only contains comments: ' + path)
        require(not re.search(r'(?im)^\s*#\s*(?:import|include)\s*[^\n]*(?:substrate|roothide|rootless|preferenceloader|ellekit|libhooker)', code),
                'jailbreak header in compiled source: ' + path)
    calls = sorted((node for node in ast.walk(builder) if isinstance(node, ast.Call) and
                    isinstance(node.func, ast.Name) and node.func.id == 'run'), key=lambda node: node.lineno)
    expected = (
        "run(sys.executable, 'scripts/toolchain.py', 'verify', '--output', 'reports/local-toolchain.json')",
        "run('/usr/bin/xcrun', '--sdk', 'iphoneos', 'clang', '-target', TARGET, '-isysroot', str(sdk), "
        "'-dynamiclib', '-fobjc-arc', '-Oz', '-fvisibility=hidden', '-Wall', '-Wextra', "
        "'-install_name', '@loader_path/' + output.name, '-framework', 'Foundation', '-framework', 'UIKit', '-framework', 'CoreGraphics', '-framework', 'QuartzCore', *SOURCE_FILES, '-o', str(staged))",
        "run('/usr/bin/codesign', '--force', '--sign', '-', '--timestamp=none', '--identifier', IDENTIFIER, str(staged))",
        "run('/usr/bin/codesign', '--verify', '--strict', str(staged))",
        "run(sys.executable, 'tests/verify_dylib.py', '--project', '.', str(staged))",
    )
    require([ast.dump(call) for call in calls] == [ast.dump(ast.parse(text, mode='eval').body) for text in expected],
            'builder must verify before clang, compile the locked SDK/TARGET with Apple-only flags, then sign and verify')
    require([ast.dump(call) for call in calls] == [ast.dump(ast.parse(text, mode='eval').body) for text in expected],
            'builder must verify before clang, compile the locked SDK/TARGET with Apple-only flags, then sign and verify')
    workflow = project / '.github/workflows/build.yml'
    if workflow.is_file():
        text = '\n'.join(line for line in workflow.read_text(encoding='utf-8').splitlines()
                           if not line.lstrip().startswith('#'))
        require(re.search(r"(?m)^\s*contents:\s*read\s*$", text) and not re.search(
            r"(?im)\baction-gh-release@|\bcontents:\s*['\"]?write\b|\bgh\s+release\b|\bgit\s+push\b|^\s+publish\s*:", text),
            'TrollFools workflow may upload artifacts but not create releases')
    checks = (
        r'(?m)^\s*contents:\s*write\s*$',
        r'(?im)^\s*publish:\s*',
        r'(?im)^\s*permissions:\s*\n(?:[^\n]*\n)*?\s+contents:\s*write\s*$',
    )
    require(not any(re.search(pattern, text) for pattern in checks),
            'TrollFools workflow must keep read-only permissions and must not create releases')
    sdk_assignment = [node for node in ast.walk(builder) if isinstance(node, ast.Assign) and
                      any(isinstance(target, ast.Name) and target.id == 'sdk' for target in node.targets)]
    require(len(sdk_assignment) == 1 and ast.dump(sdk_assignment[0].value) ==
            ast.dump(ast.parse("theos / 'sdks' / SDK_DIR", mode='eval').body), 'builder SDK path is not under THEOS/sdks')


def strip_comments(source):
    return re.sub(r'''("(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*')|/\*.*?\*/|//[^\n]*''',
                  lambda match: match[1] or ' ', source, flags=re.S)


def check_guard(project, name, bundles):
    code = strip_comments((project / ('Sources/' + name + 'Entry.m')).read_text(encoding='utf-8'))
    symbol = name.lower()
    normalized = re.sub(r'\s+', ' ', code)
    require(not re.search(r'(?m)^\s*#\s*if\s+0\b', code), 'disabled entry code is not valid evidence of a bundle guard')
    require('__attribute__((constructor)) static void ' + symbol + '_entry(void)' in normalized,
            'missing active namespaced constructor')
    require('NSString *bundleIdentifier = NSBundle.mainBundle.bundleIdentifier;' in normalized,
            'entry does not read the host bundle identifier')
    expected_ids = ', '.join('@"' + bundle + '"' for bundle in bundles)
    expected_list = 'NSArray<NSString *> *' + symbol + '_supportedBundles = @[' + expected_ids + '];'
    require(expected_list in normalized, 'runtime supported-bundle allowlist differs from manifest')
    condition = ('if (bundleIdentifier == nil || ![' + symbol +
                 '_supportedBundles containsObject:bundleIdentifier]) { return; }')
    require(condition in normalized, 'entry is not fail-closed for unsupported or nil Bundle IDs')
    require(symbol + '_initialize();' in normalized, 'entry does not call the plugin initializer after its bundle guard')
    require(re.search(r'\bstatic\s+void\s+' + symbol + r'_initialize\(void\)\s*\{', code), 'missing namespaced initializer')


def check_hook_abi(project, name):
    symbol = name.lower()
    code = strip_comments((project / ('Sources/' + name + 'Hooks.m')).read_text(encoding='utf-8'))
    start = code.find('BOOL ' + symbol + '_installHooks(void)')
    require(start >= 0, 'missing namespaced Hook installer')
    install = code[start:]
    checks = (
        (r'!\s*' + symbol + r'_methodIsDirectlyDeclared\(UILabel\.class,\s*@selector\(drawTextInRect:\),\s*&drawMethod\)',
         'base UILabel draw selector is not direct-method gated'),
        (r'const\s+char\s*\*drawArguments\[\]\s*=\s*\{\s*@encode\(id\),\s*@encode\(SEL\),\s*@encode\(CGRect\)\s*\}',
         'drawTextInRect ABI argument tuple is missing'),
        (r'!\s*' + symbol + r'_methodHasSignature\(drawMethod,\s*@encode\(void\),\s*drawArguments,\s*3\)',
         'drawTextInRect runtime ABI check is missing'),
        (r'method_setImplementation\(drawMethod,\s*\(IMP\)' + symbol + r'_drawTextInRect\)',
         'base UILabel display Hook is not installed'),
    )
    for pattern, message in checks:
        require(re.search(pattern, install), message)
    require('method_getNumberOfArguments(method)' in code and 'method_copyReturnType(method)' in code and
            'method_copyArgumentType(method, index)' in code, 'runtime method ABI validator is incomplete')
    require('objc_getClassList' not in code and 'imp_implementationWithBlock' not in code and
            'viewDidAppear:' not in code, '0.3/0.4 chat-bubble subclass Hook code must be removed')


def check_plugin_manager_registration(project, name):
    code = strip_comments((project / ('Sources/' + name + 'PluginManager.m')).read_text(encoding='utf-8'))
    for token in ('WCPluginsMgr', 'sharedInstance',
                  'registerControllerWithTitle:version:controller:',
                  'wechattextreplace_editorClassName', 'wechattextreplace_registerPluginControllerNow',
                  'UIApplicationDidBecomeActiveNotification', 'method_copyArgumentType'):
        require(token in code, 'plugin-manager registration contract is missing: ' + token)
    require('wechattextreplace_displayName = @"微信文字替换"' in code and
            'wechattextreplace_version = @"0.87"' in code,
            'plugin-manager entry title/version differs from manifest')
    require('wechattextreplace_managerMethodMatches(sharedMethod, @encode(id), sharedArguments, 2)' in code and
            'wechattextreplace_managerMethodMatches(registerMethod, @encode(void), registerArguments, 5)' in code and
            'if (argumentTypes[index] == NULL)' in code,
            'plugin-manager selectors are missing exact runtime ABI checks')
    require('registerSwitchWithTitle:' not in code,
            'text replacement must register its configuration controller, not only a switch')


def check_double_tap_quick_add(project, name):
    hooks = strip_comments((project / ('Sources/' + name + 'Hooks.m')).read_text(encoding='utf-8'))
    entry = strip_comments((project / ('Sources/' + name + 'Entry.m')).read_text(encoding='utf-8'))
    editor = strip_comments((project / ('Sources/' + name + 'Editor.m')).read_text(encoding='utf-8'))
    settings = strip_comments((project / ('Sources/' + name + 'Settings.m')).read_text(encoding='utf-8'))
    require('recognizer.numberOfTapsRequired = 2' in hooks and
            'recognizer.cancelsTouchesInView = NO' in hooks,
            'double-tap must be installed without cancelling WeChat touches')
    for token in ('shouldRecognizeSimultaneouslyWithGestureRecognizer:', 'shouldReceiveTouch:',
                  'UIWindowDidBecomeVisibleNotification', 'UIApplicationDidBecomeActiveNotification',
                  'connectedScenes', 'wechattextreplace_presentQuickAddRuleFrom:controller'):
        require(token in hooks, 'global double-tap contract missing: ' + token)
    require('wechattextreplace_installDoubleTapGestures();' in entry and
            'wechattextreplace_isInternalView(touch.view)' in hooks,
            'global double-tap startup or plugin UI filter is missing')
    require('+ (void)wechattextreplace_presentQuickAddRuleFrom:' in editor and
            '@"添加词句规则"' in editor and '@"原词"' in editor and
            '@"替换词（可留空删除命中词）"' in editor,
            'double-tap quick-add form is incomplete')
    require('wechattextreplace_saveRules:updated' in editor and
            not re.search(r'(?i)sqlite|NSPersistent|CMessageMgr|sendMessage', editor),
            'quick-add must only update plugin rules, not chat storage or sending')


def check_long_press_add_contract(project, name):
    hooks = strip_comments((project / ('Sources/' + name + 'LongPress.m')).read_text(encoding='utf-8'))
    settings = strip_comments((project / ('Sources/' + name + 'Settings.m')).read_text(encoding='utf-8'))
    store = strip_comments((project / ('Sources/' + name + 'Store.m')).read_text(encoding='utf-8'))
    editor = strip_comments((project / ('Sources/' + name + 'Editor.m')).read_text(encoding='utf-8'))
    entry = strip_comments((project / ('Sources/' + name + 'Entry.m')).read_text(encoding='utf-8'))
    require('minimumPressDuration = 0.50' in hooks and 'recognizer.cancelsTouchesInView = NO' in hooks,
            'long press must use a bounded hold without cancelling app touches')
    require('shouldRequireFailureOfGestureRecognizer:' in hooks and
            'requireGestureRecognizerToFail:gestureRecognizer' in hooks and
            'return NO;' in hooks[hooks.index('shouldRecognizeSimultaneouslyWithGestureRecognizer:'):],
            'eligible text long-press must open quick-add without simultaneous native menus')
    for token in ('[label pointInside:localPoint',
                  'wechattextreplace_longPressExcludedResponderChain', 'wechattextreplace_longPressAddEnabled',
                  'presentedViewController != nil'):
        require(token in hooks, 'long-press safe text gating missing: ' + token)
    for token in ('messagecell', 'msgcell', 'messagecontent', 'msgcontent', 'basemsgcontent'):
        require('@"' + token + '"' in hooks, 'chat message context fail-closed token missing: ' + token)
    require('wechattextreplace_setLongPressAddEnabled:sender.isOn' in settings and
            '启用长按添加' in settings and '启用图片替换' not in settings and '长按图片示例' not in settings,
            'settings must replace media switch/demo with the independent long-press switch')
    require('com.minis.wechattextreplace.long-press-add-enabled' in store and
            'return [value isKindOfClass:NSNumber.class] && [value boolValue];' in store and
            'com.minis.wechattextreplace.rules' in store and 'com.minis.wechattextreplace.quick-add-enabled' in store,
            'long-press default-off preference must not change existing rule or double-tap keys')
    require('field.text = originalText;' in editor and 'originalText:(NSString *)originalText' in editor and
            'wechattextreplace_saveRules:updated' in editor,
            'long-press original text must be editable and saved only as a rule')
    require('wechattextreplace_installLongPressGestures();' in entry,
            'entry does not install the independent long-press recognizer')
    require('CGRectContainsPoint(view.bounds, localPoint)' in hooks and
            '*blocked = coversPoint &&' in hooks and 'if (childBlocked)' in hooks and
            'CGRectContainsPoint(ancestor.bounds, ancestorPoint)' in hooks and
            'wechattextreplace_findTextLabelInViewAudited(touch.view, point, audit)' in hooks and
            'wechattextreplace_findTextLabelInViewAudited(label, point, audit)' in hooks and
            'wechattextreplace_revalidateCandidate' in hooks and
            'wechattextreplace_findTextLabelInViewAudited(hitView, point, audit)' not in hooks,
            'long-press must scope to the hit subtree and propagate only geometric obstructions')
    require('if (label != nil) return label;' in hooks and 'UIImageView.class' in hooks and
            'filter_chat_context' in hooks and 'wechattextreplace_hitSummary(audit)' in hooks and
            'wechattextreplace_imageViewIsEmptyPlaceholder' in hooks and 'label_eligible_' not in hooks and
            'pointInside:childPoint' not in hooks,
            'text traversal must continue through wrapper views and expose safe class diagnostics')
    require('com.minis.wechattextreplace.long-press-diagnostic-stages' in store and
            'wechattextreplace_recordLongPressDiagnosticStage:' in store and
            'wechattextreplace_longPressDiagnosticStages' in store and
            'gesture_began' in hooks and 'gesture_label_matched' in hooks and
            'popup_present_requested' in hooks and '复制长按诊断' in settings and
            'UIPasteboard.generalPasteboard.string = diagnostic' in settings and
            'wechattextreplace_longPressDiagnostic(label.text)' not in hooks,
            'diagnostic stages must persist through plugin defaults without logging text')
    for path in ('Sources/' + name + 'MediaHooks.m', 'Sources/' + name + 'MediaStore.m',
                 'Sources/' + name + 'MediaDecoder.m', 'Sources/' + name + 'MediaOverlay.m'):
        require(not (project / path).exists(), 'media implementation must be deleted: ' + path)
    for path in project.glob('Sources/*'):
        if path.is_file():
            code = strip_comments(path.read_text(encoding='utf-8'))
            require(not re.search(r'PHPickerViewController|UTTypeGIF|filteredMenuItems:|MMMenuItem', code),
                    'image/GIF replacement hook remains in production sources: ' + str(path.name))


def check_project(project, meta):
    """Check a generated project using its already-parsed manifest; never execute project code."""
    try:
        project = Path(project)
        require(isinstance(meta, dict), 'manifest must be an object')
        name, bundle = meta.get('name'), meta.get('bundle')
        require(isinstance(name, str) and re.fullmatch(r'[A-Z][A-Za-z0-9]*', name) and
                'xiaofei' not in name.lower(), 'invalid project namespace')
        domain = 'com.minis.' + name.lower()
        require(meta.get('package') == domain and meta.get('author') == 'Xiaofei' and
                meta.get('class_prefix') == name and meta.get('id') == meta.get('symbol_prefix') == name.lower(),
                'manifest namespace/package/author differ from project name')
        require(isinstance(bundle, str) and re.fullmatch(r'[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+', bundle) and
                bundle.lower() != 'com.apple.springboard', 'TrollFools requires an explicit App bundle, not SpringBoard')
        compatible = meta.get('compatible_bundles', [])
        require(isinstance(compatible, list) and all(isinstance(value, str) and
                re.fullmatch(r'[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+', value) and
                value.lower() != 'com.apple.springboard' for value in compatible),
                'compatible_bundles must be an array of valid non-SpringBoard bundle IDs')
        bundles = [bundle] + compatible
        require(len(set(bundles)) == len(bundles), 'bundle and compatible_bundles must be unique')
        require(meta.get('target_type') == 'dylib' and meta.get('scheme') == 'trollfools' and
                meta.get('architecture') == 'arm64', 'invalid TrollFools target metadata')
        require(meta.get('preferences') is False and meta.get('slider') is False, 'TrollFools does not support PreferenceLoader or slider')
        minimum = meta.get('minimum_ios')
        require(isinstance(minimum, str) and re.fullmatch(r'[0-9]+\.[0-9]+(?:\.[0-9]+)?', minimum), 'invalid minimum iOS')
        fields = [int(part) for part in minimum.split('.')]
        require(15 <= fields[0] <= 65535 and all(part <= 255 for part in fields[1:]), 'minimum iOS must fit Mach-O and be 15.0 or newer')
        sdk = meta.get('sdk_version')
        require(isinstance(sdk, str) and re.fullmatch(r'[0-9]+\.[0-9]+(?:\.[0-9]+)?', sdk), 'invalid manifest SDK version')
        for path in ('tweak.json', 'toolchain-lock.json', 'build.sh', 'tests/run_tests.py', 'tests/verify_dylib.py',
                     'tests/WeChatTextReplaceRulesTests.m', 'tests/WeChatTextReplacePluginManagerTests.m',
                     'tests/WeChatTextReplacePluginManagerMissingTests.m',
                     'tests/run_rules_tests.sh', 'tests/run_plugin_manager_tests.sh',
                     'tests/test_feature_contracts.py'):
            require((project / path).is_file(), 'required project file missing: ' + path)
        for path in ('control', 'Makefile', name + 'Build.mk', name + '.plist', name + 'Prefs', 'Hooks', 'layout'):
            require(not (project / path).exists(), 'jailbreak template file must not be present: ' + path)
        wrapper = (project / 'build.sh').read_text(encoding='utf-8').splitlines()
        gates = [line.strip() for line in wrapper if re.match(r'\s*python3\s+scripts/', line)]
        require(gates == ['python3 scripts/toolchain.py verify --output reports/local-toolchain.json',
                          'python3 scripts/build_dylib.py'], 'build.sh must verify before calling the native builder')
        check_builder(project, name, domain, minimum, sdk)
        check_guard(project, name, bundles)
        check_hook_abi(project, name)
        check_plugin_manager_registration(project, name)
        check_double_tap_quick_add(project, name)
        check_long_press_add_contract(project, name)
        workflow = project / '.github/workflows/build.yml'
        enabled = meta.get('github_actions')
        require(isinstance(enabled, bool) and workflow.is_file() == enabled, 'workflow presence differs from manifest')
        if enabled:
            text = '\n'.join(line for line in workflow.read_text(encoding='utf-8').splitlines()
                             if not line.lstrip().startswith('#'))
            require(all(token in text for token in ('sh tests/run_rules_tests.sh',
                    'sh tests/run_plugin_manager_tests.sh')),
                    'Actions must run rules and plugin-manager tests')
            require(re.search(r'(?m)^\s*contents:\s*read\s*$', text) and not re.search(
                r'(?im)\baction-gh-release@|\bcontents:\s*["\']?write\b|\bgh\s+release\b|\bgit\s+push\b|^\s+publish\s*:', text),
                'TrollFools workflow may upload artifacts but not create releases')
    except (ValueError, OSError, SyntaxError, TypeError) as error:
        return [str(error)]
    return []
