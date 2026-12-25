#!/usr/bin/env python3
"""`ios/Neura.xcodeproj/project.pbxproj` を、フォルダにあるファイルから作る。

Xcode 15.2 で開ける形式では、すべてのファイルを1つずつ書く必要がある。
ファイルを加える、消す、名前を変える、ビルドの設定を変えるときは、このスクリプトを実行する。

    python3 ios/tools/generate_project.py           作り直す
    python3 ios/tools/generate_project.py --check   作り直す必要があれば失敗する（CI で使う）

同じファイルからは、いつも同じ内容ができる。標準ライブラリだけを使い、Python 3.9 で動く。
"""

import hashlib
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PROJECT = ROOT / "Neura.xcodeproj" / "project.pbxproj"

# 拡張子ごとの、Xcode での種類と、入れる処理
FILE_TYPES = {
    ".swift": ("sourcecode.swift", "Sources"),
    ".xcassets": ("folder.assetcatalog", "Resources"),
    ".json": ("text.json", "Resources"),
}
PHASES = ("Sources", "Frameworks", "Resources")
APP = "Neura"
UNIT_TESTS = "NeuraTests"
UI_TESTS = "NeuraUITests"
NOTIFICATION = "NeuraNotification"
PACKAGE = "NeuraCore"


class Ref:
    """ほかの項目への参照。`comment` は、Xcode と同じように名前を書き添えるためのもの。"""

    def __init__(self, identifier, comment=None):
        self.identifier = identifier
        self.comment = comment

    def __str__(self):
        return f"{self.identifier} /* {self.comment} */" if self.comment else self.identifier


def fixed(number):
    """決まった項目の ID。スキームが参照するターゲットの ID も、これで決まる。"""
    return f"4E45555241{number:014X}"


def derived(*parts):
    """ファイルごとの ID。ほかのファイルを加えても変わらない。"""
    return "4E46" + hashlib.sha256("|".join(parts).encode()).hexdigest()[:20].upper()


PROJECT_REF = Ref(fixed(0x04), "Project object")
CONFIG_FILE = Ref(fixed(0x07), "Base.xcconfig")
PACKAGE_REF = Ref(fixed(0x22), f'XCLocalSwiftPackageReference "{PACKAGE}"')
# NeuraCore を使うターゲットごとに、参照とビルドの項目が1つずつ必要
PACKAGE_USERS = {
    APP: (Ref(fixed(0x02), PACKAGE), Ref(fixed(0x01), f"{PACKAGE} in Frameworks")),
    NOTIFICATION: (Ref(fixed(0x3B), PACKAGE), Ref(fixed(0x3C), f"{PACKAGE} in Frameworks")),
}
EMBED_PHASE = Ref(fixed(0x3D), "Embed Foundation Extensions")
EMBED_FILE = Ref(fixed(0x3E), f"{NOTIFICATION}.appex in Embed Foundation Extensions")

APP_SETTINGS = {
    "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
    "ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME": "AccentColor",
    "CODE_SIGN_ENTITLEMENTS": "Config/Neura.entitlements",
    "ENABLE_PREVIEWS": "YES",
    "GENERATE_INFOPLIST_FILE": "YES",
    "INFOPLIST_KEY_CFBundleDisplayName": "Neura",
    "INFOPLIST_KEY_UIApplicationSceneManifest_Generation": "YES",
    "INFOPLIST_KEY_UIApplicationSupportsIndirectInputEvents": "YES",
    "INFOPLIST_KEY_UILaunchScreen_Generation": "YES",
    "INFOPLIST_KEY_UISupportedInterfaceOrientations": "UIInterfaceOrientationPortrait",
    "LD_RUNPATH_SEARCH_PATHS": ["$(inherited)", "@executable_path/Frameworks"],
    "PRODUCT_NAME": "$(TARGET_NAME)",
    "SUPPORTED_PLATFORMS": "iphoneos iphonesimulator",
    "SUPPORTS_MACCATALYST": "NO",
    "SUPPORTS_MAC_DESIGNED_FOR_IPHONE_IPAD": "NO",
    "SUPPORTS_XR_DESIGNED_FOR_IPHONE_IPAD": "NO",
}
NOTIFICATION_SETTINGS = {
    "APPLICATION_EXTENSION_API_ONLY": "YES",
    "CODE_SIGN_ENTITLEMENTS": f"Config/{NOTIFICATION}.entitlements",
    "GENERATE_INFOPLIST_FILE": "YES",
    "INFOPLIST_FILE": f"Config/{NOTIFICATION}-Info.plist",
    "INFOPLIST_KEY_CFBundleDisplayName": "Neura",
    "LD_RUNPATH_SEARCH_PATHS": [
        "$(inherited)", "@executable_path/Frameworks", "@executable_path/../../Frameworks"],
    "PRODUCT_BUNDLE_IDENTIFIER": "$(inherited).Notification",
    "PRODUCT_NAME": "$(TARGET_NAME)",
    "SKIP_INSTALL": "YES",
    "SUPPORTED_PLATFORMS": "iphoneos iphonesimulator",
    "SUPPORTS_MACCATALYST": "NO",
    "SUPPORTS_MAC_DESIGNED_FOR_IPHONE_IPAD": "NO",
    "SUPPORTS_XR_DESIGNED_FOR_IPHONE_IPAD": "NO",
}
UNIT_TEST_SETTINGS = {
    "BUNDLE_LOADER": "$(TEST_HOST)",
    "GENERATE_INFOPLIST_FILE": "YES",
    "PRODUCT_BUNDLE_IDENTIFIER": f"$(inherited).{UNIT_TESTS}",
    "PRODUCT_NAME": "$(TARGET_NAME)",
    "TEST_HOST": "$(BUILT_PRODUCTS_DIR)/Neura.app/$(BUNDLE_EXECUTABLE_FOLDER_PATH)/Neura",
}
UI_TEST_SETTINGS = {
    "GENERATE_INFOPLIST_FILE": "YES",
    "PRODUCT_BUNDLE_IDENTIFIER": f"$(inherited).{UI_TESTS}",
    "PRODUCT_NAME": "$(TARGET_NAME)",
    "TEST_TARGET_NAME": APP,
}
COMMON_SETTINGS = {
    "ALWAYS_SEARCH_USER_PATHS": "NO",
    "CLANG_ENABLE_MODULES": "YES",
    "ENABLE_STRICT_OBJC_MSGSEND": "YES",
    "ENABLE_USER_SCRIPT_SANDBOXING": "YES",
    "SDKROOT": "iphoneos",
}
DEBUG_SETTINGS = {
    **COMMON_SETTINGS,
    "DEBUG_INFORMATION_FORMAT": "dwarf",
    "ENABLE_TESTABILITY": "YES",
    "GCC_OPTIMIZATION_LEVEL": "0",
    "ONLY_ACTIVE_ARCH": "YES",
    "SWIFT_ACTIVE_COMPILATION_CONDITIONS": "DEBUG $(inherited)",
    "SWIFT_OPTIMIZATION_LEVEL": "-Onone",
}
RELEASE_SETTINGS = {
    **COMMON_SETTINGS,
    "DEBUG_INFORMATION_FORMAT": "dwarf-with-dsym",
    "SWIFT_COMPILATION_MODE": "wholemodule",
    "VALIDATE_PRODUCT": "YES",
}


class Target:
    def __init__(self, name, extension, file_type, product_type, settings, ids, needs=None):
        self.name = name
        self.settings = settings
        self.product_type = product_type
        self.product_file_type = file_type
        self.ref = Ref(fixed(ids["target"]), name)
        self.product = Ref(fixed(ids["product"]), f"{name}.{extension}")
        self.phases = {phase: Ref(fixed(ids[phase]), phase) for phase in PHASES}
        self.configurations = [Ref(fixed(ids["debug"]), "Debug"), Ref(fixed(ids["release"]), "Release")]
        self.configuration_list = Ref(
            fixed(ids["list"]), f'Build configuration list for PBXNativeTarget "{name}"')
        # 先に作るターゲットへの参照。テストはアプリを、アプリは拡張機能を先に作る
        self.needs = needs
        self.dependency = Ref(fixed(ids["dependency"]), "PBXTargetDependency") if needs else None
        self.proxy = Ref(fixed(ids["proxy"]), "PBXContainerItemProxy") if needs else None


TARGETS = [
    Target(APP, "app", "wrapper.application", "com.apple.product-type.application", APP_SETTINGS, {
        "target": 0x05, "product": 0x08, "Frameworks": 0x0A, "Resources": 0x0B, "Sources": 0x0C,
        "list": 0x1A, "debug": 0x25, "release": 0x26, "dependency": 0x39, "proxy": 0x3A,
    }, needs=NOTIFICATION),
    Target(NOTIFICATION, "appex", "wrapper.app-extension", "com.apple.product-type.app-extension",
           NOTIFICATION_SETTINGS, {
               "target": 0x30, "product": 0x31, "Frameworks": 0x32, "Resources": 0x33, "Sources": 0x34,
               "list": 0x35, "debug": 0x36, "release": 0x37,
           }),
    Target(UNIT_TESTS, "xctest", "wrapper.cfbundle", "com.apple.product-type.bundle.unit-test", UNIT_TEST_SETTINGS, {
        "target": 0x1C, "product": 0x0D, "Frameworks": 0x0F, "Resources": 0x10, "Sources": 0x11,
        "list": 0x1D, "debug": 0x27, "release": 0x28, "dependency": 0x1B, "proxy": 0x03,
    }, needs=APP),
    Target(UI_TESTS, "xctest", "wrapper.cfbundle", "com.apple.product-type.bundle.ui-testing", UI_TEST_SETTINGS, {
        "target": 0x1F, "product": 0x12, "Frameworks": 0x14, "Resources": 0x15, "Sources": 0x16,
        "list": 0x20, "debug": 0x29, "release": 0x2A, "dependency": 0x1E, "proxy": 0x06,
    }, needs=APP),
]
TARGET_BY_NAME = {target.name: target for target in TARGETS}


# --- 項目を作る ---


def add_folder(objects, folder, phase_files):
    """`folder` の中を1つずつ加え、グループへの参照を返す。`phase_files` には、処理ごとのファイルを加える。"""
    path = folder.relative_to(ROOT).as_posix()
    children = []
    for item in sorted(folder.iterdir(), key=lambda item: item.name):
        if item.name.startswith("."):
            continue
        item_path = item.relative_to(ROOT).as_posix()
        if item.is_dir() and item.suffix not in FILE_TYPES:
            children.append(add_folder(objects, item, phase_files))
            continue
        if item.suffix not in FILE_TYPES:
            raise SystemExit(f"[ERROR] {item_path}: この種類のファイルの扱いが FILE_TYPES にない")
        file_type, phase = FILE_TYPES[item.suffix]
        file_ref = Ref(derived("file", item_path), item.name)
        build_ref = Ref(derived("build", item_path), f"{item.name} in {phase}")
        objects[file_ref] = {
            "isa": "PBXFileReference", "lastKnownFileType": file_type, "path": item.name, "sourceTree": "<group>",
        }
        objects[build_ref] = {"isa": "PBXBuildFile", "fileRef": file_ref}
        phase_files[phase].append(build_ref)
        children.append(file_ref)
    # 空のフォルダは Git に入らないので、加えない
    children = [child for child in children if child is not None]
    if not children:
        return None
    group = Ref(derived("group", path), folder.name)
    objects[group] = {"isa": "PBXGroup", "children": children, "path": folder.name, "sourceTree": "<group>"}
    return group


def check_names(target, files):
    """同じ名前の Swift ファイルや資源は、1つのアプリに入れられない。"""
    names = [ref.comment for ref in files]
    for name in sorted({name for name in names if names.count(name) > 1}):
        raise SystemExit(f"[ERROR] {target.name}: 同じ名前のファイルが2つある: {name}")


def add_configurations(objects, list_ref, refs, settings, base=None):
    for ref, values in zip(refs, settings):
        objects[ref] = {
            "isa": "XCBuildConfiguration", **({"baseConfigurationReference": base} if base else {}),
            "buildSettings": dict(sorted(values.items())), "name": ref.comment,
        }
    objects[list_ref] = {
        "isa": "XCConfigurationList", "buildConfigurations": refs,
        "defaultConfigurationIsVisible": "0", "defaultConfigurationName": "Release",
    }


def add_target(objects, target):
    phase_files = {phase: [] for phase in PHASES}
    group = add_folder(objects, ROOT / target.name, phase_files)
    for files in phase_files.values():
        check_names(target, files)
    # NeuraTests は、アプリに入った NeuraCore を使う。両方に入れると、同じ型が2つできる
    package_product, package_file = PACKAGE_USERS.get(target.name, (None, None))
    if package_product:
        phase_files["Frameworks"].append(package_file)
        objects[package_product] = {"isa": "XCSwiftPackageProductDependency", "productName": PACKAGE}
        objects[package_file] = {"isa": "PBXBuildFile", "productRef": package_product}
    for phase, ref in target.phases.items():
        objects[ref] = {
            "isa": f"PBX{phase}BuildPhase", "buildActionMask": "2147483647",
            "files": phase_files[phase], "runOnlyForDeploymentPostprocessing": "0",
        }
    objects[target.product] = {
        "isa": "PBXFileReference", "explicitFileType": target.product_file_type, "includeInIndex": "0",
        "path": target.product.comment, "sourceTree": "BUILT_PRODUCTS_DIR",
    }
    if target.needs:
        needed = TARGET_BY_NAME[target.needs].ref
        objects[target.proxy] = {
            "isa": "PBXContainerItemProxy", "containerPortal": PROJECT_REF, "proxyType": "1",
            "remoteGlobalIDString": needed.identifier, "remoteInfo": target.needs,
        }
        objects[target.dependency] = {"isa": "PBXTargetDependency", "target": needed, "targetProxy": target.proxy}
    phases = list(target.phases.values())
    if target.name == APP:
        objects[EMBED_FILE] = {
            "isa": "PBXBuildFile", "fileRef": TARGET_BY_NAME[NOTIFICATION].product,
            "settings": {"ATTRIBUTES": ["RemoveHeadersOnCopy"]},
        }
        # 13 は、アプリの中の拡張機能を置く場所
        objects[EMBED_PHASE] = {
            "isa": "PBXCopyFilesBuildPhase", "buildActionMask": "2147483647", "dstPath": "",
            "dstSubfolderSpec": "13", "files": [EMBED_FILE], "name": EMBED_PHASE.comment,
            "runOnlyForDeploymentPostprocessing": "0",
        }
        phases.append(EMBED_PHASE)
    objects[target.ref] = {
        "isa": "PBXNativeTarget",
        "buildConfigurationList": target.configuration_list,
        "buildPhases": phases,
        "buildRules": [],
        "dependencies": [target.dependency] if target.dependency else [],
        "name": target.name,
        "packageProductDependencies": [package_product] if package_product else [],
        "productName": target.name,
        "productReference": target.product,
        "productType": target.product_type,
    }
    add_configurations(
        objects, target.configuration_list, target.configurations, [target.settings, target.settings])
    return group


def make_objects():
    objects = {}
    groups = [add_target(objects, target) for target in TARGETS]

    config_group = Ref(fixed(0x18), "Config")
    products_group = Ref(fixed(0x19), "Products")
    main_group = Ref(fixed(0x17))
    objects[CONFIG_FILE] = {
        "isa": "PBXFileReference", "lastKnownFileType": "text.xcconfig",
        "path": "Base.xcconfig", "sourceTree": "<group>",
    }
    objects[config_group] = {
        "isa": "PBXGroup", "children": [CONFIG_FILE], "path": "Config", "sourceTree": "<group>"}
    objects[products_group] = {
        "isa": "PBXGroup", "children": [target.product for target in TARGETS],
        "name": "Products", "sourceTree": "<group>",
    }
    objects[main_group] = {
        "isa": "PBXGroup", "children": [config_group, *groups, products_group], "sourceTree": "<group>"}

    objects[PACKAGE_REF] = {"isa": "XCLocalSwiftPackageReference", "relativePath": PACKAGE}

    configuration_list = Ref(fixed(0x21), f'Build configuration list for PBXProject "{APP}"')
    add_configurations(
        objects, configuration_list, [Ref(fixed(0x23), "Debug"), Ref(fixed(0x24), "Release")],
        [DEBUG_SETTINGS, RELEASE_SETTINGS], base=CONFIG_FILE)
    app = TARGETS[0].ref
    objects[PROJECT_REF] = {
        "isa": "PBXProject",
        "attributes": {
            "BuildIndependentTargetsInParallel": "1",
            "LastSwiftUpdateCheck": "1520",
            "LastUpgradeCheck": "1520",
            "TargetAttributes": {
                target.ref.identifier: {
                    "CreatedOnToolsVersion": "15.2",
                    **({"TestTargetID": app.identifier} if target.needs == APP else {}),
                } for target in TARGETS
            },
        },
        "buildConfigurationList": configuration_list,
        "compatibilityVersion": "Xcode 15.0",
        "developmentRegion": "ja",
        "hasScannedForEncodings": "0",
        "knownRegions": ["ja", "Base"],
        "mainGroup": main_group,
        "packageReferences": [PACKAGE_REF],
        "productRefGroup": products_group,
        "projectDirPath": "",
        "projectRoot": "",
        "targets": [target.ref for target in TARGETS],
    }
    return objects


# --- Xcode と同じ形で書く ---


def quoted(text):
    if re.fullmatch(r"[A-Za-z0-9_$./]+", text):
        return text
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"') + '"'


def written(value, depth):
    """`depth` が `None` なら、1行で書く。"""
    if isinstance(value, Ref):
        return str(value)
    if isinstance(value, str):
        return quoted(value)
    if isinstance(value, dict):
        fields = [f"{quoted(key)} = {written(item, None if depth is None else depth + 1)};"
                  for key, item in value.items()]
        opening, closing = "{", "}"
    else:
        fields = [f"{written(item, None if depth is None else depth + 1)}," for item in value]
        opening, closing = "(", ")"
    if depth is None:
        return opening + "".join(f"{field} " for field in fields) + closing
    lines = "".join("\t" * (depth + 1) + field + "\n" for field in fields)
    return f"{opening}\n{lines}" + "\t" * depth + closing


def project_text():
    objects = make_objects()
    lines = [
        "// !$*UTF8*$!", "{", "\tarchiveVersion = 1;", "\tclasses = {", "\t};",
        "\tobjectVersion = 60;", "\tobjects = {",
    ]
    for isa in sorted({fields["isa"] for fields in objects.values()}):
        lines += ["", f"/* Begin {isa} section */"]
        depth = None if isa in ("PBXBuildFile", "PBXFileReference") else 2
        section = [(ref, fields) for ref, fields in objects.items() if fields["isa"] == isa]
        for ref, fields in sorted(section, key=lambda entry: entry[0].identifier):
            lines.append(f"\t\t{ref} = {written(fields, depth)};")
        lines.append(f"/* End {isa} section */")
    lines += ["\t};", f"\trootObject = {PROJECT_REF};", "}"]
    return "\n".join(lines) + "\n"


def views_without_main_actor():
    """`@MainActor` のない画面の型。iOS 17 の SDK では `body` だけが対象なので、Xcode 15.2 でエラーになる。"""
    declaration = re.compile(
        r"^[ \t]*(?:(?:private|fileprivate|internal|public) )?struct (\w+)[^{\n]*:[^{]*"
        r"\b(?:View|ViewModifier|App|UIViewControllerRepresentable)\b", re.MULTILINE)
    missing = []
    for path in sorted((ROOT / APP).rglob("*.swift")):
        text = path.read_text(encoding="utf-8")
        for found in declaration.finditer(text):
            before = text[:found.start()].rstrip("\n").rsplit("\n", 1)[-1]
            if "@MainActor" not in before + found.group(0):
                missing.append(f"{path.relative_to(ROOT)}: {found.group(1)}")
    return missing


def main(arguments):
    if arguments not in ([], ["--check"]):
        raise SystemExit("使い方: python3 ios/tools/generate_project.py [--check]")
    missing = views_without_main_actor()
    if missing:
        raise SystemExit("[ERROR] generate_project: @MainActor がない画面の型: " + ", ".join(missing))
    text = project_text()
    current = PROJECT.read_text(encoding="utf-8") if PROJECT.exists() else ""
    if text == current:
        print("[INFO]  generate_project: project.pbxproj は最新")
    elif arguments:
        raise SystemExit(
            "[ERROR] generate_project: project.pbxproj がファイルの一覧や設定と合わない。"
            "`python3 ios/tools/generate_project.py` を実行してコミットする")
    else:
        PROJECT.write_text(text, encoding="utf-8")
        print("[INFO]  generate_project: project.pbxproj を作り直した")


if __name__ == "__main__":
    main(sys.argv[1:])
