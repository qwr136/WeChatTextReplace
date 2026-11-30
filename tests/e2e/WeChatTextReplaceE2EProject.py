#!/usr/bin/env python3
"""Generate a dependency-free Xcode project referencing the real production sources."""
import json
from pathlib import Path
import plistlib
import sys
import xml.etree.ElementTree as ET

HOST = 'WeChatTextReplaceE2EHost'
TEST = 'WeChatTextReplaceLongPressE2ETests'
BUNDLE = 'com.minis.' + HOST

def generate(root, destination):
    destination = Path(destination).resolve()
    destination.mkdir(parents=True, exist_ok=True)
    project = destination / 'WeChatTextReplaceE2E.xcodeproj'
    project.mkdir(exist_ok=True)
    objects = {}
    def obj(isa, **fields):
        key = '%024X' % (len(objects) + 1)
        objects[key] = dict(isa=isa, **fields)
        return key
    def configs(extra):
        common = dict(CLANG_ENABLE_OBJC_ARC='YES', CLANG_ENABLE_MODULES='YES',
            SDKROOT='iphonesimulator', IPHONEOS_DEPLOYMENT_TARGET='15.0',
            CODE_SIGNING_ALLOWED='NO', TARGETED_DEVICE_FAMILY='1,2',
            GCC_OPTIMIZATION_LEVEL='0', DEBUG_INFORMATION_FORMAT='dwarf',
            ONLY_ACTIVE_ARCH='YES', ENABLE_USER_SCRIPT_SANDBOXING='YES')
        common.update(extra)
        ids = [obj('XCBuildConfiguration', name=name, buildSettings=common.copy()) for name in ('Debug', 'Release')]
        return obj('XCConfigurationList', buildConfigurations=ids, defaultConfigurationIsVisible='0', defaultConfigurationName='Debug')
    app_product = obj('PBXFileReference', explicitFileType='wrapper.application', path=HOST + '.app', sourceTree='BUILT_PRODUCTS_DIR')
    test_product = obj('PBXFileReference', explicitFileType='wrapper.cfbundle', path=TEST + '.xctest', sourceTree='BUILT_PRODUCTS_DIR')
    product_group = obj('PBXGroup', children=[app_product, test_product], name='Products', sourceTree='<group>')
    references = []
    def sources(paths):
        builds = []
        for path in paths:
            ref = obj('PBXFileReference', lastKnownFileType='sourcecode.c.objc', path=str(path), sourceTree='<absolute>')
            references.append(ref)
            builds.append(obj('PBXBuildFile', fileRef=ref))
        return obj('PBXSourcesBuildPhase', buildActionMask='2147483647', files=builds, runOnlyForDeploymentPostprocessing='0')
    app_sources = sources([root / 'tests/e2e/WeChatTextReplaceE2EHost.m'] + [root / ('Sources/WeChatTextReplace' + name + '.m') for name in ('LongPress', 'LongPressRecognizer', 'Editor', 'Store', 'Rules', 'Hooks')])
    test_sources = sources([root / 'tests/e2e/WeChatTextReplaceLongPressE2ETests.m'])
    def frameworks():
        return obj('PBXFrameworksBuildPhase', buildActionMask='2147483647', files=[], runOnlyForDeploymentPostprocessing='0')
    app = obj('PBXNativeTarget', name=HOST, productName=HOST, productReference=app_product,
        productType='com.apple.product-type.application', buildPhases=[app_sources, frameworks()],
        buildRules=[], dependencies=[], buildConfigurationList=configs(dict(
            PRODUCT_NAME=HOST, PRODUCT_BUNDLE_IDENTIFIER=BUNDLE, INFOPLIST_FILE=str(destination / 'Host-Info.plist'),
            HEADER_SEARCH_PATHS=[str(root / 'Sources')], OTHER_LDFLAGS=['-framework', 'UIKit', '-framework', 'Foundation', '-framework', 'CoreGraphics', '-framework', 'QuartzCore'],
            LD_RUNPATH_SEARCH_PATHS=['$(inherited)', '@executable_path/Frameworks'])))
    proxy = obj('PBXContainerItemProxy', proxyType='1', remoteGlobalIDString=app, remoteInfo=HOST)
    dependency = obj('PBXTargetDependency', target=app, targetProxy=proxy)
    test = obj('PBXNativeTarget', name=TEST, productName=TEST, productReference=test_product,
        productType='com.apple.product-type.bundle.ui-testing', buildPhases=[test_sources, frameworks()],
        buildRules=[], dependencies=[dependency], buildConfigurationList=configs(dict(
            PRODUCT_NAME=TEST, PRODUCT_BUNDLE_IDENTIFIER=BUNDLE + '.UITests', GENERATE_INFOPLIST_FILE='YES',
            TEST_TARGET_NAME=HOST, ENABLE_TESTING_SEARCH_PATHS='YES',
            OTHER_LDFLAGS=['-framework', 'XCTest'],
            LD_RUNPATH_SEARCH_PATHS=['$(inherited)', '@executable_path/Frameworks', '@loader_path/Frameworks'])))
    group = obj('PBXGroup', children=references + [product_group], sourceTree='<group>')
    project_id = obj('PBXProject', attributes=dict(LastUpgradeCheck='1640', TargetAttributes={test: {'TestTargetID': app}}),
        buildConfigurationList=configs({}), compatibilityVersion='Xcode 14.0', developmentRegion='en',
        hasScannedForEncodings='0', knownRegions=['en', 'Base'], mainGroup=group, productRefGroup=product_group,
        projectDirPath='', projectRoot='', targets=[app, test])
    objects[proxy]['containerPortal'] = project_id
    def serialize(value):
        if isinstance(value, dict):
            return '{\n' + ''.join(serialize(k) + ' = ' + serialize(v) + ';\n' for k, v in value.items()) + '}'
        if isinstance(value, list):
            return '(' + ', '.join(serialize(item) for item in value) + ')'
        return json.dumps(str(value), ensure_ascii=True)
    document = dict(archiveVersion='1', classes={}, objectVersion='56', objects=objects, rootObject=project_id)
    (project / 'project.pbxproj').write_text('// !$*UTF8*$!\n' + serialize(document) + '\n')
    info = dict(CFBundleIdentifier=BUNDLE, CFBundleExecutable=HOST, CFBundleName=HOST,
        CFBundlePackageType='APPL', CFBundleVersion='1', CFBundleShortVersionString='0.86',
        LSRequiresIPhoneOS=True, UILaunchScreen={},
        UIApplicationSceneManifest=dict(UIApplicationSupportsMultipleScenes=False,
            UISceneConfigurations={'UIWindowSceneSessionRoleApplication': [dict(
                UISceneConfigurationName='WeChatTextReplaceE2E',
                UISceneDelegateClassName='WeChatTextReplaceE2ESceneDelegate')]}))
    (destination / 'Host-Info.plist').write_bytes(plistlib.dumps(info))
    scheme = ET.Element('Scheme', LastUpgradeVersion='1640', version='1.7')
    action = ET.SubElement(scheme, 'BuildAction', parallelizeBuildables='NO', buildImplicitDependencies='YES')
    entries = ET.SubElement(action, 'BuildActionEntries')
    def reference(parent, identifier, name, suffix):
        ET.SubElement(parent, 'BuildableReference', BuildableIdentifier='primary', BlueprintIdentifier=identifier,
            BuildableName=name + suffix, BlueprintName=name, ReferencedContainer='container:WeChatTextReplaceE2E.xcodeproj')
    for identifier, name, suffix in [(app, HOST, '.app'), (test, TEST, '.xctest')]:
        entry = ET.SubElement(entries, 'BuildActionEntry', buildForTesting='YES', buildForRunning='YES' if identifier == app else 'NO', buildForProfiling='NO', buildForArchiving='NO', buildForAnalyzing='YES')
        reference(entry, identifier, name, suffix)
    test_action = ET.SubElement(scheme, 'TestAction', buildConfiguration='Debug', selectedDebuggerIdentifier='Xcode.DebuggerFoundation.Debugger.LLDB', selectedLauncherIdentifier='Xcode.IDEFoundation.Launcher.LLDB', shouldUseLaunchSchemeArgsEnv='YES')
    testables = ET.SubElement(test_action, 'Testables')
    testable = ET.SubElement(testables, 'TestableReference', skipped='NO', parallelizable='NO')
    reference(testable, test, TEST, '.xctest')
    launch = ET.SubElement(scheme, 'LaunchAction', buildConfiguration='Debug', selectedDebuggerIdentifier='Xcode.DebuggerFoundation.Debugger.LLDB', selectedLauncherIdentifier='Xcode.IDEFoundation.Launcher.LLDB', launchStyle='0', useCustomWorkingDirectory='NO', ignoresPersistentStateOnLaunch='NO', debugDocumentVersioning='YES', allowLocationSimulation='YES')
    reference(ET.SubElement(launch, 'BuildableProductRunnable', runnableDebuggingMode='0'), app, HOST, '.app')
    shared = project / 'xcshareddata/xcschemes'
    shared.mkdir(parents=True, exist_ok=True)
    ET.ElementTree(scheme).write(shared / 'WeChatTextReplaceE2E.xcscheme', encoding='utf-8', xml_declaration=True)
    return project

if __name__ == '__main__':
    root = Path(__file__).resolve().parents[2]
    if len(sys.argv) != 2:
        raise SystemExit('Usage: WeChatTextReplaceE2EProject.py OUTPUT_DIRECTORY')
    print(generate(root, sys.argv[1]))
