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
                       'Sources/' + name + 'Editor.m', 'Sources/' + name + 'Hooks.m',
                       'Sources/' + name + 'PluginManager.m')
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
        "'-install_name', '@loader_path/' + output.name, '-framework', 'Foundation', '-framework', 'UIKit', *SOURCE_FILES, '-o', str(staged))",
        "run('/usr/bin/codesign', '--force', '--sign', '-', '--timestamp=none', '--identifier', IDENTIFIER, str(staged))",
        "run('/usr/bin/codesign', '--verify', '--strict', str(staged))",
        "run(sys.executable, 'tests/verify_dylib.py', '--project', '.', str(staged))",
    )
    require([ast.dump(call) for call in calls] == [ast.dump(ast.parse(text, mode='eval').body) for text in expected],
            'builder must verify before clang, compile the locked SDK/TARGET with Apple-only flags, then sign and verify')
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
        (r'!\s*' + symbol + r'_methodIsDirectlyDeclared\(cls,\s*@selector\(drawTextInRect:\),\s*&drawMethod\)',
         'UILabel draw selector is not direct-method gated'),
        (r'const\s+char\s*\*drawArguments\[\]\s*=\s*\{\s*@encode\(id\),\s*@encode\(SEL\),\s*@encode\(CGRect\)\s*\}',
         'drawTextInRect ABI argument tuple is missing'),
        (r'!\s*' + symbol + r'_methodHasSignature\(drawMethod,\s*@encode\(void\),\s*drawArguments,\s*3\)',
         'drawTextInRect runtime ABI check is missing'),
        (symbol + r'_installDrawHookForClass\(UILabel\.class,\s*YES\)',
         'base UILabel draw Hook is not required'),
        (symbol + r'_methodIsDirectlyDeclared\(UIViewController\.class,\s*@selector\(viewDidAppear:\),\s*&appearMethod\)',
         'viewDidAppear rescan hook is not direct-method gated'),
        (r'const\s+char\s*\*appearArguments\[\]\s*=\s*\{\s*@encode\(id\),\s*@encode\(SEL\),\s*@encode\(BOOL\)\s*\}',
         'viewDidAppear ABI argument tuple is missing'),
        (symbol + r'_methodHasSignature\(appearMethod,\s*@encode\(void\),\s*appearArguments,\s*3\)',
         'viewDidAppear runtime ABI check is missing'),
        (symbol + r'_scanLoadedLabelSubclasses\(NO\)',
         'late UILabel subclasses are not rescanned'),
        (r'imp_implementationWithBlock\(\^\(__unsafe_unretained UILabel \*label, CGRect rect\)',
         'per-class draw IMP forwarding block is missing'),
        (r'cls\s*!=\s*UILabel\.class\s*&&\s*' + symbol + r'_isLabelSubclass\(cls\)',
         'UILabel subclass filter is missing'),
    )
    for pattern, message in checks:
        require(re.search(pattern, code), message)
    require('method_getNumberOfArguments(method)' in code and 'method_copyReturnType(method)' in code and
            'method_copyArgumentType(method, index)' in code, 'runtime method ABI validator is incomplete')
    require('wechattextreplace_originalViewDidAppear = originalAppearance' in code and
            'original(controller, selector, animated);' in code,
            'viewDidAppear hook must retain and forward the original IMP')


def check_plugin_manager_registration(project, name):
    code = strip_comments((project / ('Sources/' + name + 'PluginManager.m')).read_text(encoding='utf-8'))
    for token in ('WCPluginsMgr', 'sharedInstance',
                  'registerControllerWithTitle:version:controller:',
                  'wechattextreplace_editorClassName', 'wechattextreplace_registerPluginControllerNow',
                  'UIApplicationDidBecomeActiveNotification', 'method_copyArgumentType'):
        require(token in code, 'plugin-manager registration contract is missing: ' + token)
    require('wechattextreplace_displayName = @"微信文字替换"' in code and
            'wechattextreplace_version = @"0.4"' in code,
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
    for token in ('recognizer.numberOfTapsRequired = 2', 'recognizer.cancelsTouchesInView = NO',
                  'shouldRecognizeSimultaneouslyWithGestureRecognizer:',
                  'shouldReceiveTouch:', 'UIWindowDidBecomeVisibleNotification',
                  'UIApplicationDidBecomeActiveNotification', 'connectedScenes',
                  'wechattextreplace_presentQuickAddRuleFrom:controller'):
        require(token in hooks, 'global double-tap contract missing: ' + token)
    require('wechattextreplace_installDoubleTapGestures();' in entry,
            'entry does not install the global double-tap recognizer')
    require('wechattextreplace_isInternalView(touch.view)' in hooks,
            'double-tap recognizer must ignore plugin-owned editor views')
    require('+ (void)wechattextreplace_presentQuickAddRuleFrom:' in editor and
            '@"添加词句规则"' in editor and '@"原词"' in editor and '@"替换词（可留空删除命中词）"' in editor,
            'double-tap quick-add form is incomplete')
    require('wechattextreplace_saveRules:updated' in editor and
            not re.search(r'(?i)sqlite|NSPersistent|CMessageMgr|sendMessage', editor),
            'quick-add must only update plugin rules, not chat storage or sending')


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
                     'tests/WeChatTextReplacePluginManagerMissingTests.m', 'tests/run_rules_tests.sh',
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
        workflow = project / '.github/workflows/build.yml'
        enabled = meta.get('github_actions')
        require(isinstance(enabled, bool) and workflow.is_file() == enabled, 'workflow presence differs from manifest')
        if enabled:
            text = '\n'.join(line for line in workflow.read_text(encoding='utf-8').splitlines()
                             if not line.lstrip().startswith('#'))
            require('sh tests/run_rules_tests.sh' in text and 'sh tests/run_plugin_manager_tests.sh' in text,
                    'Actions must run rules and plugin-manager runtime tests')
            require(re.search(r'(?m)^\s*contents:\s*read\s*$', text) and not re.search(
                r'(?im)\baction-gh-release@|\bcontents:\s*["\']?write\b|\bgh\s+release\b|\bgit\s+push\b|^\s+publish\s*:', text),
                'TrollFools workflow may upload artifacts but not create releases')
    except (ValueError, OSError, SyntaxError, TypeError) as error:
        return [str(error)]
    return []
