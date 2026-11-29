"""Source and mocked wrapper contracts; never runs clang, codesign or prepare."""

import json
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

from source_checks import check_project
from test_verify_dylib import specimen
from verify_dylib import verify_dylib

ROOT = Path(__file__).resolve().parent.parent
SOURCE = Path('Sources/WeChatTextReplaceEntry.m')
RULES_SOURCE = Path('Sources/WeChatTextReplaceRules.m')
STORE_SOURCE = Path('Sources/WeChatTextReplaceStore.m')
EDITOR_SOURCE = Path('Sources/WeChatTextReplaceEditor.m')
HOOKS_SOURCE = Path('Sources/WeChatTextReplaceHooks.m')
PLUGIN_MANAGER_SOURCE = Path('Sources/WeChatTextReplacePluginManager.m')
SETTINGS_SOURCE = Path('Sources/WeChatTextReplaceSettings.m')
MEDIA_DECODER_SOURCE = Path('Sources/WeChatTextReplaceMediaDecoder.m')
MEDIA_STORE_SOURCE = Path('Sources/WeChatTextReplaceMediaStore.m')
MEDIA_OVERLAY_SOURCE = Path('Sources/WeChatTextReplaceMediaOverlay.m')
MEDIA_HOOKS_SOURCE = Path('Sources/WeChatTextReplaceMediaHooks.m')


class SourceContractTests(unittest.TestCase):
    def test_static_policy_on_generated_project(self):
        meta = json.loads((ROOT / 'tweak.json').read_text(encoding='utf-8'))
        self.assertEqual(check_project(ROOT, meta), [])

    def test_mutations_fail_static_policy(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp) / 'project'
            shutil.copytree(ROOT, root, ignore=shutil.ignore_patterns('.git', 'artifacts', 'reports', '__pycache__'))
            meta = json.loads((root / 'tweak.json').read_text(encoding='utf-8'))
            for relative, edit, message in (
                (SOURCE, lambda src: '/*' + src + '*/', 'contains comments'),
                (SOURCE, lambda src: src.replace('return;', ''), 'fail-closed'),
                (SOURCE, lambda src: src.replace('wechattextreplace_entry', 'other_entry'), 'active namespaced constructor'),
                (SOURCE, lambda src: src.replace('@"com.tencent.wx"', '@"com.example.other"'), 'allowlist differs'),
                (SOURCE, lambda src: src.replace('@"com.tencent.xin"', '@"com.tencent.xin", @"com.example.other"'), 'allowlist differs'),
                (SOURCE, lambda src: '#import <substrate.h>\n' + src, 'jailbreak header'),
                (HOOKS_SOURCE, lambda src: src.replace('!wechattextreplace_methodHasSignature(drawMethod, @encode(void), drawArguments, 3)', 'YES'),
                 'drawTextInRect runtime ABI check is missing'),
                (PLUGIN_MANAGER_SOURCE, lambda src: src.replace('registerControllerWithTitle:version:controller:', 'unknownRegistrationSelector'),
                 'plugin-manager registration contract is missing'),
                (Path('scripts/build_dylib.py'), lambda src: src.replace('arm64-apple-ios', 'arm64e-apple-ios'), 'TARGET differs'),
                (Path('scripts/build_dylib.py'), lambda src: src.replace("*SOURCE_FILES, '-o'", "*SOURCE_FILES, '-lsubstrate', '-o'"), 'Apple-only'),
                (Path('build.sh'), lambda src: src.replace('\npython3 scripts/toolchain.py', '\n# python3 scripts/toolchain.py'), 'verify before'),
            ):
                with self.subTest(file=relative, message=message):
                    path = root / relative
                    original = path.read_text(encoding='utf-8')
                    path.write_text(edit(original), encoding='utf-8')
                    self.assertTrue(any(message in error for error in check_project(root, meta)))
                    path.write_text(original, encoding='utf-8')
            if meta['github_actions']:
                flow = root / '.github/workflows/build.yml'
                flow.write_text(flow.read_text(encoding='utf-8') + '\n    permissions:\n      contents: write\n', encoding='utf-8')
                self.assertTrue(any('not create releases' in error for error in check_project(root, meta)))

    @unittest.skipUnless(shutil.which('sh') and shutil.which('python3'), 'POSIX wrapper needs sh and python3')
    def test_verified_compile_order_and_fail_closed_publication(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            shutil.copyfile(ROOT / 'build.sh', root / 'build.sh')
            (root / 'scripts').mkdir()
            build = (ROOT / 'scripts/build_dylib.py').read_text(encoding='utf-8')
            (root / 'scripts/build_dylib.py').write_text(build.replace('/usr/bin/xcrun', './mock-clang')
                                                          .replace('/usr/bin/codesign', './mock-codesign'), encoding='utf-8')
            for name, text in {
                'mock-clang': '''#!/bin/sh
set -eu
printf '%s\\n' clang >> order
printf '%s\\n' "$@" > compile.args
[ "$FAIL_STAGE" != clang ] || exit 41
for out do :; done
cp fixture.bin "$out"
''',
                'mock-codesign': '''#!/bin/sh
set -eu
stage=sign
[ "$1" != --verify ] || stage=native-verify
printf '%s\\n' "$stage" >> order
[ "$FAIL_STAGE" != "$stage" ]
''',
            }.items():
                path = root / name
                path.write_text(text, encoding='utf-8')
                path.chmod(0o755)
            (root / 'scripts/toolchain.py').write_text(
                'import os, sys\nfrom pathlib import Path\n'
                'assert sys.argv[1:] == ["verify", "--output", "reports/local-toolchain.json"]\n'
                'with Path("order").open("a") as f: f.write("verify\\n")\n'
                'sys.exit(42 if os.environ["FAIL_STAGE"] == "verify" else 0)\n', encoding='utf-8')
            (root / 'tests').mkdir()
            shutil.copyfile(ROOT / 'tests/verify_dylib.py', root / 'tests/verify_dylib.py')
            shutil.copyfile(ROOT / 'tweak.json', root / 'tweak.json')
            theos = root / 'test SDK tree'
            sdk = theos / 'sdks/iPhoneOS16.5.sdk'
            sdk.mkdir(parents=True)
            artifact = root / 'artifacts/WeChatTextReplace.dylib'
            artifact.parent.mkdir()
            verified = ['verify', 'verify']
            signed = verified + ['clang', 'sign', 'native-verify']
            for phase, order in (('verify', ['verify']), ('clang', verified + ['clang']),
                                 ('sign', verified + ['clang', 'sign']),
                                 ('native-verify', signed), ('offline', signed), ('', signed)):
                with self.subTest(phase=phase):
                    (root / 'order').unlink(missing_ok=True)
                    artifact.write_bytes(b'stale')
                    (root / 'fixture.bin').write_bytes(b'not Mach-O' if phase == 'offline' else specimen())
                    env = dict(os.environ, THEOS=str(theos), FAIL_STAGE=phase, PYTHONDONTWRITEBYTECODE='1')
                    proc = subprocess.run(['sh', str(root / 'build.sh')], cwd=root.parent, env=env,
                                          capture_output=True, text=True)
                    self.assertEqual(proc.returncode == 0, phase == '', proc.stderr)
                    self.assertEqual((root / 'order').read_text().splitlines(), order)
                    self.assertEqual(artifact.is_file(), phase == '')
                    self.assertFalse(list(artifact.parent.glob('.build.*')))
                    if phase == 'offline':
                        self.assertIn('truncated Mach-O header', proc.stderr)
            self.assertEqual((root / 'compile.args').read_text().splitlines()[:-1],
                             ['--sdk', 'iphoneos', 'clang', '-target', 'arm64-apple-ios15.0',
                              '-isysroot', str(sdk), '-dynamiclib', '-fobjc-arc', '-Oz', '-fvisibility=hidden',
                              '-Wall', '-Wextra', '-install_name', '@loader_path/WeChatTextReplace.dylib',
                              '-framework', 'Foundation', '-framework', 'UIKit', '-framework', 'ImageIO',
                              '-framework', 'CoreGraphics', '-framework', 'PhotosUI',
                              '-framework', 'UniformTypeIdentifiers', '-framework', 'QuartzCore',
                              str(SOURCE), str(RULES_SOURCE), str(STORE_SOURCE), str(EDITOR_SOURCE),
                              str(SETTINGS_SOURCE), str(HOOKS_SOURCE), str(PLUGIN_MANAGER_SOURCE),
                              str(MEDIA_DECODER_SOURCE), str(MEDIA_STORE_SOURCE), str(MEDIA_OVERLAY_SOURCE),
                              str(MEDIA_HOOKS_SOURCE), '-o'])
            self.assertEqual(verify_dylib(artifact, project=root)['architecture'], 'arm64')
