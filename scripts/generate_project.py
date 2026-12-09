#!/usr/bin/env python3
"""Generate iPhoneOrganiser.xcodeproj/project.pbxproj.

The project file is checked in, so you do not need to run this script. It exists
so the file list can be rebuilt quickly after adding or renaming a file:

    python3 scripts/generate_project.py
"""

import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
APP_DIR = "iPhoneOrganiser"
TEST_DIR = "iPhoneOrganiserTests"
BUNDLE_ID = "com.lucasowen.iphoneorganiser"

APP_SOURCES = [
    ("App", ["iPhoneOrganiserApp.swift", "RootView.swift", "AppRouter.swift"]),
    ("Config", ["AppConfig.swift"]),
    ("Design", ["Theme.swift", "Components.swift", "Haptics.swift", "TabBar.swift"]),
    ("Models", ["Enums.swift", "TaskItem.swift", "ProjectItem.swift", "InboxItem.swift", "ConnectorAccount.swift"]),
    ("Services", ["DateText.swift", "FocusModels.swift", "FocusEngine.swift", "FocusPlanner.swift",
                  "InboxService.swift", "SeedData.swift", "QuickAddParser.swift", "FreebuffBridge.swift",
                  "AssistantService.swift", "DataBriefing.swift", "HTTPClient.swift", "KeychainStore.swift"]),
    ("Connectors", ["ConnectorProvider.swift", "ConnectorManager.swift", "SampleFeed.swift", "MicrosoftAuth.swift",
                    "MicrosoftGraphConnector.swift", "GitHubConnector.swift", "EventKitConnector.swift",
                    "NotionConnector.swift", "RSSConnector.swift", "SchoolFeedConnector.swift"]),
    ("Features/Today", ["TodayView.swift", "FocusCard.swift"]),
    ("Features/Inbox", ["InboxView.swift", "InboxDetailView.swift"]),
    ("Features/Tasks", ["TasksView.swift", "TaskRows.swift", "TaskEditorView.swift", "QuickAddView.swift"]),
    ("Features/Focus", ["FocusView.swift"]),
    ("Features/Ask", ["AskSheet.swift"]),
    ("Features/Settings", ["SettingsView.swift"]),
    ("Features/Connectors", ["ConnectorsView.swift"]),
]

TEST_SOURCES = ["FocusEngineTests.swift", "QuickAddParserTests.swift", "InboxServiceTests.swift", "BridgeTests.swift"]

_counter = [0]


def new_id():
    _counter[0] += 1
    return "A1B2C3D4E5F6%012X" % _counter[0]


class Group:
    def __init__(self, name, path):
        self.id = new_id()
        self.name = name
        self.path = path
        self.child_groups = []
        self.group_map = {}
        self.files = []  # (ref_id, build_id, filename, file_type)

    def group(self, name):
        if name not in self.group_map:
            child = Group(name, name)
            self.group_map[name] = child
            self.child_groups.append(child)
        return self.group_map[name]

    def add(self, filename, file_type="sourcecode.swift", build=True):
        ref = new_id()
        build_id = new_id() if build else None
        self.files.append((ref, build_id, filename, file_type))


def build_tree():
    app = Group("iPhoneOrganiser", APP_DIR)
    info_ref = new_id()
    app.files.append((info_ref, None, "Info.plist", "text.plist.xml"))

    resources = app.group("Resources")
    assets_ref = new_id()
    assets_build = new_id()
    resources.files.append((assets_ref, assets_build, "Assets.xcassets", "folder.assetcatalog"))

    for folder, filenames in APP_SOURCES:
        current = app
        for part in folder.split("/"):
            current = current.group(part)
        for filename in filenames:
            current.add(filename)

    tests = Group("iPhoneOrganiserTests", TEST_DIR)
    for filename in TEST_SOURCES:
        tests.add(filename)

    return app, tests, info_ref, assets_ref, assets_build


def walk_sources(group, parent_path=""):
    """Yield (build_id, relative path, filename) for every file in the tree."""
    current = os.path.join(parent_path, group.path) if parent_path else group.path
    for (_ref, build_id, filename, _type) in group.files:
        yield build_id, os.path.join(current, filename), filename, _type
    for child in group.child_groups:
        yield from walk_sources(child, current)


def render_group(group, lines, indent=2, root_relative=""):
    pad = "\t" * indent
    lines.append("%s%s /* %s */ = {" % (pad, group.id, group.name))
    lines.append("%s\tisa = PBXGroup;" % pad)
    lines.append("%s\tchildren = (" % pad)
    for child in group.child_groups:
        lines.append("%s\t\t%s /* %s */," % (pad, child.id, child.name))
    for (ref, _build, filename, _type) in group.files:
        lines.append("%s\t\t%s /* %s */," % (pad, ref, filename))
    lines.append("%s\t);" % pad)
    lines.append('%s\tpath = "%s";' % (pad, group.path))
    lines.append('%s\tsourceTree = "<group>";' % pad)
    lines.append("%s};" % pad)
    lines.append("")
    for child in group.child_groups:
        render_group(child, lines, indent)


def file_reference_line(filename, file_type):
    if file_type == "folder.assetcatalog":
        return 'lastKnownFileType = folder.assetcatalog; path = %s;' % filename
    if file_type == "text.plist.xml":
        return 'lastKnownFileType = text.plist.xml; path = %s;' % filename
    return 'lastKnownFileType = sourcecode.swift; path = %s;' % filename


def build_config(identifier, name, settings):
    lines = ["\t\t%s /* %s */ = {" % (identifier, name)]
    lines.append("\t\t\tisa = XCBuildConfiguration;")
    lines.append("\t\t\tbuildSettings = {")
    for setting in settings:
        lines.append("\t\t\t\t%s" % setting)
    lines.append("\t\t\t};")
    lines.append("\t\t\tname = %s;" % name)
    lines.append("\t\t};")
    return lines


def config_list(identifier, debug_id, release_id):
    return [
        "\t\t%s = {" % identifier,
        "\t\t\tisa = XCConfigurationList;",
        "\t\t\tbuildConfigurations = (",
        "\t\t\t\t%s /* Debug */," % debug_id,
        "\t\t\t\t%s /* Release */," % release_id,
        "\t\t\t);",
        "\t\t\tdefaultConfigurationIsVisible = 0;",
        "\t\t\tdefaultConfigurationName = Release;",
        "\t\t};",
    ]


COMMON_SETTINGS = [
    "ALWAYS_SEARCH_USER_PATHS = NO;",
    "CLANG_ANALYZER_NONNULL = YES;",
    "CLANG_ENABLE_MODULES = YES;",
    "CLANG_ENABLE_OBJC_ARC = YES;",
    "CLANG_WARN_BOOL_CONVERSION = YES;",
    "CLANG_WARN_CONSTANT_CONVERSION = YES;",
    "CLANG_WARN_EMPTY_BODY = YES;",
    "CLANG_WARN_ENUM_CONVERSION = YES;",
    "CLANG_WARN_INFINITE_RECURSION = YES;",
    "CLANG_WARN_INT_CONVERSION = YES;",
    "CLANG_WARN_UNREACHABLE_CODE = YES;",
    "COPY_PHASE_STRIP = NO;",
    "ENABLE_STRICT_OBJC_MSGSEND = YES;",
    "GCC_NO_COMMON_BLOCKS = YES;",
    "GCC_WARN_ABOUT_RETURN_TYPE = YES_ERROR;",
    "GCC_WARN_UNUSED_FUNCTION = YES;",
    "GCC_WARN_UNUSED_VARIABLE = YES;",
    "IPHONEOS_DEPLOYMENT_TARGET = 17.0;",
    "SDKROOT = iphoneos;",
    "SWIFT_VERSION = 5.0;",
]

DEBUG_ONLY = [
    "DEBUG_INFORMATION_FORMAT = dwarf;",
    "ENABLE_TESTABILITY = YES;",
    "GCC_OPTIMIZATION_LEVEL = 0;",
    "ONLY_ACTIVE_ARCH = YES;",
    "SWIFT_ACTIVE_COMPILATION_CONDITIONS = \"DEBUG $(inherited)\";",
    "SWIFT_OPTIMIZATION_LEVEL = \"-Onone\";",
]

RELEASE_ONLY = [
    "DEBUG_INFORMATION_FORMAT = \"dwarf-with-dsym\";",
    "ENABLE_NS_ASSERTIONS = NO;",
    "SWIFT_COMPILATION_MODE = wholemodule;",
    "SWIFT_OPTIMIZATION_LEVEL = \"-O\";",
    "VALIDATE_PRODUCT = YES;",
]

APP_SETTINGS = [
    "ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;",
    "ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME = AccentColor;",
    "CODE_SIGN_STYLE = Automatic;",
    "CURRENT_PROJECT_VERSION = 1;",
    "ENABLE_PREVIEWS = YES;",
    "GENERATE_INFOPLIST_FILE = NO;",
    "INFOPLIST_FILE = iPhoneOrganiser/Info.plist;",
    "LD_RUNPATH_SEARCH_PATHS = (",
    "\t\"$(inherited)\",",
    "\t\"@executable_path/Frameworks\",",
    ");",
    "MARKETING_VERSION = 1.0;",
    "PRODUCT_BUNDLE_IDENTIFIER = %s;" % BUNDLE_ID,
    "PRODUCT_NAME = \"$(TARGET_NAME)\";",
    "SWIFT_EMIT_LOC_STRINGS = YES;",
    "TARGETED_DEVICE_FAMILY = \"1,2\";",
]

TEST_SETTINGS = [
    "ALWAYS_EMBED_SWIFT_STANDARD_LIBRARIES = YES;",
    "BUNDLE_LOADER = \"$(TEST_HOST)\";",
    "CODE_SIGN_STYLE = Automatic;",
    "CURRENT_PROJECT_VERSION = 1;",
    "GENERATE_INFOPLIST_FILE = YES;",
    "MARKETING_VERSION = 1.0;",
    "PRODUCT_BUNDLE_IDENTIFIER = %sTests;" % BUNDLE_ID,
    "PRODUCT_NAME = \"$(TARGET_NAME)\";",
    "SWIFT_EMIT_LOC_STRINGS = NO;",
    "TARGETED_DEVICE_FAMILY = \"1,2\";",
    "TEST_HOST = \"$(BUILT_PRODUCTS_DIR)/iPhoneOrganiser.app/iPhoneOrganiser\";",
]


def main():
    app, tests, info_ref, assets_ref, assets_build = build_tree()

    # Fail early if a listed file is not on disk.
    missing = []
    for _build, path, _name, _type in walk_sources(app, os.path.dirname(APP_DIR)):
        if path.endswith(".swift") and not os.path.exists(os.path.join(ROOT, path)):
            missing.append(path)
    for _build, path, _name, _type in walk_sources(tests, os.path.dirname(TEST_DIR)):
        if path.endswith(".swift") and not os.path.exists(os.path.join(ROOT, path)):
            missing.append(path)
    if missing:
        print("Missing files:", file=sys.stderr)
        for path in missing:
            print("  " + path, file=sys.stderr)
        return 1

    project_id = new_id()
    app_target = new_id()
    test_target = new_id()
    main_group_id = new_id()
    products_group_id = new_id()
    product_ref = new_id()
    test_product_ref = new_id()

    frameworks_app = new_id()
    frameworks_test = new_id()
    sources_phase_app = new_id()
    sources_phase_test = new_id()
    resources_phase_app = new_id()
    resources_phase_test = new_id()

    proxy_id = new_id()
    dependency_id = new_id()

    config_list_project = new_id()
    config_list_app = new_id()
    config_list_test = new_id()
    debug_project = new_id()
    release_project = new_id()
    debug_app = new_id()
    release_app = new_id()
    debug_test = new_id()
    release_test = new_id()

    app_sources = [item for item in walk_sources(app, os.path.dirname(APP_DIR)) if item[0] and item[1].endswith(".swift")]
    test_sources = [item for item in walk_sources(tests, os.path.dirname(TEST_DIR)) if item[0] and item[1].endswith(".swift")]

    # build id -> file ref id
    ref_lookup = {}
    for group in (app, tests):
        stack = [group]
        while stack:
            current = stack.pop()
            stack.extend(current.child_groups)
            for (ref, build_id, _filename, _type) in current.files:
                if build_id:
                    ref_lookup[build_id] = ref

    lines = []
    lines.append("// !$*UTF8*$!")
    lines.append("{")
    lines.append("\tarchiveVersion = 1;")
    lines.append("\tclasses = {")
    lines.append("\t};")
    lines.append("\tobjectVersion = 56;")
    lines.append("\tobjects = {")
    lines.append("")
    lines.append("/* Begin PBXBuildFile section */")
    for (build_id, path, filename, _type) in app_sources + test_sources:
        lines.append("\t\t%s /* %s in Sources */ = {isa = PBXBuildFile; fileRef = %s /* %s */; };"
                     % (build_id, filename, ref_lookup[build_id], filename))
    lines.append("\t\t%s /* Assets.xcassets in Resources */ = {isa = PBXBuildFile; fileRef = %s /* Assets.xcassets */; };"
                 % (assets_build, assets_ref))
    lines.append("/* End PBXBuildFile section */")
    lines.append("")

    lines.append("/* Begin PBXContainerItemProxy section */")
    lines.append("\t\t%s /* PBXContainerItemProxy */ = {" % proxy_id)
    lines.append("\t\t\tisa = PBXContainerItemProxy;")
    lines.append("\t\t\tcontainerPortal = %s /* Project object */;" % project_id)
    lines.append("\t\t\tproxyType = 1;")
    lines.append("\t\t\tremoteGlobalIDString = %s;" % app_target)
    lines.append("\t\t\tremoteInfo = iPhoneOrganiser;")
    lines.append("\t\t};")
    lines.append("/* End PBXContainerItemProxy section */")
    lines.append("")

    lines.append("/* Begin PBXFileReference section */")
    lines.append('\t\t%s /* iPhoneOrganiser.app */ = {isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = iPhoneOrganiser.app; sourceTree = BUILT_PRODUCTS_DIR; };' % product_ref)
    lines.append('\t\t%s /* iPhoneOrganiserTests.xctest */ = {isa = PBXFileReference; explicitFileType = wrapper.cfbundle; includeInIndex = 0; path = iPhoneOrganiserTests.xctest; sourceTree = BUILT_PRODUCTS_DIR; };' % test_product_ref)
    lines.append('\t\t%s /* Info.plist */ = {isa = PBXFileReference; lastKnownFileType = text.plist.xml; path = Info.plist; sourceTree = "<group>"; };' % info_ref)
    lines.append('\t\t%s /* Assets.xcassets */ = {isa = PBXFileReference; lastKnownFileType = folder.assetcatalog; path = Assets.xcassets; sourceTree = "<group>"; };' % assets_ref)
    for group in (app, tests):
        stack = [group]
        while stack:
            current = stack.pop()
            stack.extend(current.child_groups)
            for (ref, build_id, filename, file_type) in current.files:
                if file_type == "sourcecode.swift":
                    lines.append('\t\t%s /* %s */ = {isa = PBXFileReference; %s sourceTree = "<group>"; };'
                                 % (ref, filename, file_reference_line(filename, file_type)))
    lines.append("/* End PBXFileReference section */")
    lines.append("")

    lines.append("/* Begin PBXFrameworksBuildPhase section */")
    for phase in (frameworks_app, frameworks_test):
        lines.append("\t\t%s /* Frameworks */ = {" % phase)
        lines.append("\t\t\tisa = PBXFrameworksBuildPhase;")
        lines.append("\t\t\tbuildActionMask = 2147483647;")
        lines.append("\t\t\tfiles = (")
        lines.append("\t\t\t);")
        lines.append("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
        lines.append("\t\t};")
    lines.append("/* End PBXFrameworksBuildPhase section */")
    lines.append("")

    lines.append("/* Begin PBXGroup section */")
    lines.append("\t\t%s = {" % main_group_id)
    lines.append("\t\t\tisa = PBXGroup;")
    lines.append("\t\t\tchildren = (")
    lines.append("\t\t\t\t%s /* iPhoneOrganiser */," % app.id)
    lines.append("\t\t\t\t%s /* iPhoneOrganiserTests */," % tests.id)
    lines.append("\t\t\t\t%s /* Products */," % products_group_id)
    lines.append("\t\t\t);")
    lines.append('\t\t\tsourceTree = "<group>";')
    lines.append("\t\t};")
    lines.append("\t\t%s /* Products */ = {" % products_group_id)
    lines.append("\t\t\tisa = PBXGroup;")
    lines.append("\t\t\tchildren = (")
    lines.append("\t\t\t\t%s /* iPhoneOrganiser.app */," % product_ref)
    lines.append("\t\t\t\t%s /* iPhoneOrganiserTests.xctest */," % test_product_ref)
    lines.append("\t\t\t);")
    lines.append("\t\t\tname = Products;")
    lines.append('\t\t\tsourceTree = "<group>";')
    lines.append("\t\t};")
    lines.append("")
    render_group(app, lines)
    render_group(tests, lines)
    lines.append("/* End PBXGroup section */")
    lines.append("")

    lines.append("/* Begin PBXNativeTarget section */")
    lines.append("\t\t%s /* iPhoneOrganiser */ = {" % app_target)
    lines.append("\t\t\tisa = PBXNativeTarget;")
    lines.append("\t\t\tbuildConfigurationList = %s;" % config_list_app)
    lines.append("\t\t\tbuildPhases = (")
    lines.append("\t\t\t\t%s /* Sources */," % sources_phase_app)
    lines.append("\t\t\t\t%s /* Frameworks */," % frameworks_app)
    lines.append("\t\t\t\t%s /* Resources */," % resources_phase_app)
    lines.append("\t\t\t);")
    lines.append("\t\t\tbuildRules = (")
    lines.append("\t\t\t);")
    lines.append("\t\t\tdependencies = (")
    lines.append("\t\t\t);")
    lines.append("\t\t\tname = iPhoneOrganiser;")
    lines.append("\t\t\tproductName = iPhoneOrganiser;")
    lines.append("\t\t\tproductReference = %s /* iPhoneOrganiser.app */;" % product_ref)
    lines.append('\t\t\tproductType = "com.apple.product-type.application";')
    lines.append("\t\t};")
    lines.append("\t\t%s /* iPhoneOrganiserTests */ = {" % test_target)
    lines.append("\t\t\tisa = PBXNativeTarget;")
    lines.append("\t\t\tbuildConfigurationList = %s;" % config_list_test)
    lines.append("\t\t\tbuildPhases = (")
    lines.append("\t\t\t\t%s /* Sources */," % sources_phase_test)
    lines.append("\t\t\t\t%s /* Frameworks */," % frameworks_test)
    lines.append("\t\t\t\t%s /* Resources */," % resources_phase_test)
    lines.append("\t\t\t);")
    lines.append("\t\t\tbuildRules = (")
    lines.append("\t\t\t);")
    lines.append("\t\t\tdependencies = (")
    lines.append("\t\t\t\t%s /* PBXTargetDependency */," % dependency_id)
    lines.append("\t\t\t);")
    lines.append("\t\t\tname = iPhoneOrganiserTests;")
    lines.append("\t\t\tproductName = iPhoneOrganiserTests;")
    lines.append("\t\t\tproductReference = %s /* iPhoneOrganiserTests.xctest */;" % test_product_ref)
    lines.append('\t\t\tproductType = "com.apple.product-type.bundle.unit-test";')
    lines.append("\t\t};")
    lines.append("/* End PBXNativeTarget section */")
    lines.append("")

    lines.append("/* Begin PBXProject section */")
    lines.append("\t\t%s /* Project object */ = {" % project_id)
    lines.append("\t\t\tisa = PBXProject;")
    lines.append("\t\t\tattributes = {")
    lines.append("\t\t\t\tBuildIndependentTargetsInParallel = 1;")
    lines.append("\t\t\t\tLastSwiftUpdateCheck = 1500;")
    lines.append("\t\t\t\tLastUpgradeCheck = 1500;")
    lines.append("\t\t\t\tTargetAttributes = {")
    lines.append("\t\t\t\t\t%s = {" % app_target)
    lines.append("\t\t\t\t\t\tCreatedOnToolsVersion = 15.0;")
    lines.append("\t\t\t\t\t};")
    lines.append("\t\t\t\t\t%s = {" % test_target)
    lines.append("\t\t\t\t\t\tCreatedOnToolsVersion = 15.0;")
    lines.append("\t\t\t\t\t\tTestTargetID = %s;" % app_target)
    lines.append("\t\t\t\t\t};")
    lines.append("\t\t\t\t};")
    lines.append("\t\t\t};")
    lines.append("\t\t\tbuildConfigurationList = %s;" % config_list_project)
    lines.append('\t\t\tcompatibilityVersion = "Xcode 14.0";')
    lines.append("\t\t\tdevelopmentRegion = en;")
    lines.append("\t\t\thasScannedForEncodings = 0;")
    lines.append("\t\t\tknownRegions = (")
    lines.append("\t\t\t\ten,")
    lines.append("\t\t\t\tBase,")
    lines.append("\t\t\t);")
    lines.append("\t\t\tmainGroup = %s;" % main_group_id)
    lines.append("\t\t\tproductRefGroup = %s /* Products */;" % products_group_id)
    lines.append('\t\t\tprojectDirPath = "";')
    lines.append('\t\t\tprojectRoot = "";')
    lines.append("\t\t\ttargets = (")
    lines.append("\t\t\t\t%s /* iPhoneOrganiser */," % app_target)
    lines.append("\t\t\t\t%s /* iPhoneOrganiserTests */," % test_target)
    lines.append("\t\t\t);")
    lines.append("\t\t};")
    lines.append("/* End PBXProject section */")
    lines.append("")

    lines.append("/* Begin PBXResourcesBuildPhase section */")
    lines.append("\t\t%s /* Resources */ = {" % resources_phase_app)
    lines.append("\t\t\tisa = PBXResourcesBuildPhase;")
    lines.append("\t\t\tbuildActionMask = 2147483647;")
    lines.append("\t\t\tfiles = (")
    lines.append("\t\t\t\t%s /* Assets.xcassets in Resources */," % assets_build)
    lines.append("\t\t\t);")
    lines.append("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
    lines.append("\t\t};")
    lines.append("\t\t%s /* Resources */ = {" % resources_phase_test)
    lines.append("\t\t\tisa = PBXResourcesBuildPhase;")
    lines.append("\t\t\tbuildActionMask = 2147483647;")
    lines.append("\t\t\tfiles = (")
    lines.append("\t\t\t);")
    lines.append("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
    lines.append("\t\t};")
    lines.append("/* End PBXResourcesBuildPhase section */")
    lines.append("")

    lines.append("/* Begin PBXSourcesBuildPhase section */")
    lines.append("\t\t%s /* Sources */ = {" % sources_phase_app)
    lines.append("\t\t\tisa = PBXSourcesBuildPhase;")
    lines.append("\t\t\tbuildActionMask = 2147483647;")
    lines.append("\t\t\tfiles = (")
    for (build_id, _path, filename, _type) in app_sources:
        lines.append("\t\t\t\t%s /* %s in Sources */," % (build_id, filename))
    lines.append("\t\t\t);")
    lines.append("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
    lines.append("\t\t};")
    lines.append("\t\t%s /* Sources */ = {" % sources_phase_test)
    lines.append("\t\t\tisa = PBXSourcesBuildPhase;")
    lines.append("\t\t\tbuildActionMask = 2147483647;")
    lines.append("\t\t\tfiles = (")
    for (build_id, _path, filename, _type) in test_sources:
        lines.append("\t\t\t\t%s /* %s in Sources */," % (build_id, filename))
    lines.append("\t\t\t);")
    lines.append("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
    lines.append("\t\t};")
    lines.append("/* End PBXSourcesBuildPhase section */")
    lines.append("")

    lines.append("/* Begin PBXTargetDependency section */")
    lines.append("\t\t%s /* PBXTargetDependency */ = {" % dependency_id)
    lines.append("\t\t\tisa = PBXTargetDependency;")
    lines.append("\t\t\ttarget = %s /* iPhoneOrganiser */;" % app_target)
    lines.append("\t\t\ttargetProxy = %s /* PBXContainerItemProxy */;" % proxy_id)
    lines.append("\t\t};")
    lines.append("/* End PBXTargetDependency section */")
    lines.append("")

    lines.append("/* Begin XCBuildConfiguration section */")
    lines.extend(build_config(debug_project, "Debug", COMMON_SETTINGS + DEBUG_ONLY))
    lines.extend(build_config(release_project, "Release", COMMON_SETTINGS + RELEASE_ONLY))
    lines.extend(build_config(debug_app, "Debug", APP_SETTINGS))
    lines.extend(build_config(release_app, "Release", APP_SETTINGS))
    lines.extend(build_config(debug_test, "Debug", TEST_SETTINGS))
    lines.extend(build_config(release_test, "Release", TEST_SETTINGS))
    lines.append("/* End XCBuildConfiguration section */")
    lines.append("")

    lines.append("/* Begin XCConfigurationList section */")
    lines.extend(config_list(config_list_project, debug_project, release_project))
    lines.extend(config_list(config_list_app, debug_app, release_app))
    lines.extend(config_list(config_list_test, debug_test, release_test))
    lines.append("/* End XCConfigurationList section */")
    lines.append("\t};")
    lines.append("\trootObject = %s /* Project object */;" % project_id)
    lines.append("}")
    lines.append("")

    project_dir = os.path.join(ROOT, APP_DIR, "iPhoneOrganiser.xcodeproj")
    os.makedirs(project_dir, exist_ok=True)
    with open(os.path.join(project_dir, "project.pbxproj"), "w") as handle:
        handle.write("\n".join(lines))

    write_scheme(project_dir, app_target, test_target)
    write_workspace(project_dir)
    print("Wrote %s" % os.path.join(project_dir, "project.pbxproj"))
    print("%d app sources, %d test sources" % (len(app_sources), len(test_sources)))
    return 0


def write_scheme(project_dir, app_target, test_target):
    scheme_dir = os.path.join(project_dir, "xcshareddata", "xcschemes")
    os.makedirs(scheme_dir, exist_ok=True)
    template = """<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion = "1500" version = "1.7">
   <BuildAction parallelizeBuildables = "YES" buildImplicitDependencies = "YES">
      <BuildActionEntries>
         <BuildActionEntry buildForTesting = "YES" buildForRunning = "YES" buildForProfiling = "YES" buildForArchiving = "YES" buildForAnalyzing = "YES">
            <BuildableReference BuildableIdentifier = "primary" BlueprintIdentifier = "__APP__" BuildableName = "iPhoneOrganiser.app" BlueprintName = "iPhoneOrganiser" ReferencedContainer = "container:iPhoneOrganiser.xcodeproj"/>
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <TestAction buildConfiguration = "Debug" selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB" shouldUseLaunchSchemeArgsEnv = "YES">
      <Testables>
         <TestableReference skipped = "NO">
            <BuildableReference BuildableIdentifier = "primary" BlueprintIdentifier = "__TESTS__" BuildableName = "iPhoneOrganiserTests.xctest" BlueprintName = "iPhoneOrganiserTests" ReferencedContainer = "container:iPhoneOrganiser.xcodeproj"/>
         </TestableReference>
      </Testables>
   </TestAction>
   <LaunchAction buildConfiguration = "Debug" selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB" launchStyle = "0" useCustomWorkingDirectory = "NO" ignoresPersistentStateOnLaunch = "NO" debugDocumentVersioning = "YES" debugServiceExtension = "internal" allowLocationSimulation = "YES">
      <BuildableProductRunnable runnableDebuggingMode = "0">
         <BuildableReference BuildableIdentifier = "primary" BlueprintIdentifier = "__APP__" BuildableName = "iPhoneOrganiser.app" BlueprintName = "iPhoneOrganiser" ReferencedContainer = "container:iPhoneOrganiser.xcodeproj"/>
      </BuildableProductRunnable>
   </LaunchAction>
   <ProfileAction buildConfiguration = "Release" shouldUseLaunchSchemeArgsEnv = "YES" savedToolIdentifier = "" useCustomWorkingDirectory = "NO" debugDocumentVersioning = "YES">
      <BuildableProductRunnable runnableDebuggingMode = "0">
         <BuildableReference BuildableIdentifier = "primary" BlueprintIdentifier = "__APP__" BuildableName = "iPhoneOrganiser.app" BlueprintName = "iPhoneOrganiser" ReferencedContainer = "container:iPhoneOrganiser.xcodeproj"/>
      </BuildableProductRunnable>
   </ProfileAction>
   <AnalyzeAction buildConfiguration = "Debug"/>
   <ArchiveAction buildConfiguration = "Release" revealArchiveInOrganizer = "YES"/>
</Scheme>
"""
    text = template.replace("__APP__", app_target).replace("__TESTS__", test_target)
    with open(os.path.join(scheme_dir, "iPhoneOrganiser.xcscheme"), "w") as handle:
        handle.write(text)


def write_workspace(project_dir):
    workspace_dir = os.path.join(project_dir, "project.xcworkspace")
    os.makedirs(workspace_dir, exist_ok=True)
    contents = """<?xml version="1.0" encoding="UTF-8"?>
<Workspace version = "1.0">
   <FileRef location = "self:">
   </FileRef>
</Workspace>
"""
    with open(os.path.join(workspace_dir, "contents.xcworkspacedata"), "w") as handle:
        handle.write(contents)


if __name__ == "__main__":
    sys.exit(main())
