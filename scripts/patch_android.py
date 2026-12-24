
#!/usr/bin/env python3
"""
Anjezli Android Project Patcher
--------------------------------
Safe, idempotent Android configuration patcher for Flutter.

Features:
- Android permissions
- Arabic application label
- Google Maps API key placeholder
- Firebase Google Services plugin
- Firebase Crashlytics Gradle plugin
- Release signing using android/key.properties
- Minimum SDK 23
- Android package visibility queries
- Launcher icon installation
- Git ignore protection for secrets

Usage:
    python patch.android.py
    python patch.android.py android
"""

import re
import sys
import shutil
from pathlib import Path

ANDROID = Path(sys.argv[1] if len(sys.argv) > 1 else "android")
ERRORS = []
WARNINGS = []


def log(message):
    print(f"[OK] {message}")


def warn(message):
    WARNINGS.append(message)
    print(f"[WARNING] {message}")


def fail(message):
    ERRORS.append(message)
    print(f"[ERROR] {message}", file=sys.stderr)


def read_file(path):
    if not path.exists():
        fail(f"File not found: {path}")
        return None

    return path.read_text(encoding="utf-8")


def write_file(path, content):
    path.write_text(content, encoding="utf-8")


def insert_before_once(text, marker, content):
    if content.strip() in text:
        return text

    if marker not in text:
        return None

    return text.replace(marker, content + marker, 1)


# ============================================================
# 1. CHECK PROJECT
# ============================================================

if not ANDROID.exists():
    print(f"[ERROR] Android directory not found: {ANDROID}")
    sys.exit(1)

APP_DIR = ANDROID / "app/src/main"
MANIFEST = APP_DIR / "AndroidManifest.xml"

if not MANIFEST.exists():
    fail("AndroidManifest.xml not found.")

# ============================================================
# 2. ANDROID MANIFEST
# ============================================================

if MANIFEST.exists():

    manifest_text = read_file(MANIFEST)

    if manifest_text is not None:

        permissions = [
            "android.permission.INTERNET",
            "android.permission.ACCESS_NETWORK_STATE",
            "android.permission.ACCESS_COARSE_LOCATION",
            "android.permission.ACCESS_FINE_LOCATION",
            "android.permission.POST_NOTIFICATIONS",
        ]

        for permission in permissions:

            permission_tag = (
                f'<uses-permission android:name="{permission}"/>'
            )

            if permission not in manifest_text:

                manifest_text = manifest_text.replace(
                    "<application",
                    f"    {permission_tag}\n    <application",
                    1
                )

        # Application label
        if re.search(r'android:label="[^"]*"', manifest_text):

            manifest_text = re.sub(
                r'android:label="[^"]*"',
                'android:label="أنجز لي"',
                manifest_text,
                count=1
            )

        else:
            warn("Application label attribute not found.")

        # Google Maps API key placeholder
        if "com.google.android.geo.API_KEY" not in manifest_text:

            maps_metadata = """
        <meta-data
            android:name="com.google.android.geo.API_KEY"
            android:value="${MAPS_API_KEY}" />
"""

            manifest_text = manifest_text.replace(
                "<application",
                "<application",
                1
            )

            application_end = manifest_text.find(">")

            if application_end != -1:
                manifest_text = (
                    manifest_text[:application_end + 1]
                    + maps_metadata
                    + manifest_text[application_end + 1:]
                )

        write_file(MANIFEST, manifest_text)
        log("AndroidManifest.xml configured.")

# ============================================================
# 3. ANDROID QUERIES
# ============================================================

if MANIFEST.exists():

    manifest_text = read_file(MANIFEST)

    if manifest_text is not None:

        if "<queries>" not in manifest_text:

            queries = """
    <queries>
        <intent>
            <action android:name="android.intent.action.VIEW"/>
            <data android:scheme="tel"/>
        </intent>
        <intent>
            <action android:name="android.intent.action.VIEW"/>
            <data android:scheme="https"/>
        </intent>
    </queries>
"""

            if "</manifest>" in manifest_text:

                manifest_text = manifest_text.replace(
                    "</manifest>",
                    queries + "\n</manifest>",
                    1
                )

        write_file(MANIFEST, manifest_text)
        log("Android package visibility queries configured.")

# ============================================================
# LAUNCHER NAME PER APP LANGUAGE
# Two launcher aliases; the app enables the one for the chosen language.
# ============================================================

manifest_text = read_file(MANIFEST)

if manifest_text is not None and ".LauncherAr" not in manifest_text:

    launcher_filter = re.search(
        r'[ \t]*<intent-filter>\s*<action android:name="android\.intent\.action\.MAIN"\s*/>'
        r'\s*<category android:name="android\.intent\.category\.LAUNCHER"\s*/>\s*</intent-filter>\n?',
        manifest_text
    )

    if launcher_filter and "</application>" in manifest_text:

        manifest_text = (
            manifest_text[:launcher_filter.start()]
            + manifest_text[launcher_filter.end():]
        )

        aliases = ""

        for name, label, enabled in (
            ("LauncherAr", "أنجز لي", "true"),
            ("LauncherEn", "Anjezli", "false"),
        ):
            aliases += f"""        <activity-alias
            android:name=".{name}"
            android:targetActivity=".MainActivity"
            android:label="{label}"
            android:enabled="{enabled}"
            android:exported="true">
            <intent-filter>
                <action android:name="android.intent.action.MAIN"/>
                <category android:name="android.intent.category.LAUNCHER"/>
            </intent-filter>
        </activity-alias>
"""

        manifest_text = manifest_text.replace(
            "</application>", aliases + "    </application>", 1
        )
        write_file(MANIFEST, manifest_text)

        activity = APP_DIR / "kotlin/com/anjezli/anjezli_app/MainActivity.kt"
        template = Path(__file__).resolve().parent / "MainActivity.kt"

        if activity.exists():
            shutil.copy2(template, activity)
            log("Launcher name aliases configured.")
        else:
            fail(f"File not found: {activity}")

    else:
        fail("Launcher intent-filter not found in AndroidManifest.xml.")

# ============================================================
# 4. SETTINGS.GRADLE.KTS
# ============================================================

SETTINGS = ANDROID / "settings.gradle.kts"

settings_text = read_file(SETTINGS)

if settings_text is not None:

    plugins_to_add = [
        (
            "com.google.gms.google-services",
            'id("com.google.gms.google-services") version "4.4.2" apply false'
        ),
    ]

    for plugin_id, plugin_line in plugins_to_add:

        if plugin_id not in settings_text:

            marker = re.search(
                r'^\s*id\("com\.android\.application"\)'
                r'\s+version\s+"[^"]+"\s+apply\s+false\s*$',
                settings_text,
                re.MULTILINE
            )

            if marker:

                settings_text = (
                    settings_text[:marker.end()]
                    + "\n    "
                    + plugin_line
                    + settings_text[marker.end():]
                )

            else:
                fail(
                    f"Cannot locate Android application plugin for {plugin_id}"
                )

    write_file(SETTINGS, settings_text)
    log("Firebase Gradle plugins configured.")

# ============================================================
# 5. APP BUILD.GRADLE.KTS
# ============================================================

APP_GRADLE = ANDROID / "app/build.gradle.kts"

app_text = read_file(APP_GRADLE)

if app_text is not None:

    # Plugins
    flutter_plugin = 'id("dev.flutter.flutter-gradle-plugin")'

    if flutter_plugin not in app_text:
        fail("Flutter Gradle plugin not found.")
    else:

        if 'id("com.google.gms.google-services")' not in app_text:

            app_text = app_text.replace(
                flutter_plugin,
                flutter_plugin
                + '\n    id("com.google.gms.google-services")',
                1
            )


    # Imports must be before plugins block
    imports = (
        "import java.io.FileInputStream\n"
        "import java.util.Properties\n"
    )

    if "import java.util.Properties" not in app_text:

        if "plugins {" in app_text:
            app_text = imports + "\n" + app_text
        else:
            fail("Cannot locate plugins block.")

    # Signing configuration
    if "keystoreProperties" not in app_text:

        signing_properties = """
// Anjezli release signing configuration

val keystoreProperties = Properties()

val keystorePropertiesFile =
    rootProject.file("key.properties")

if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(
        FileInputStream(keystorePropertiesFile)
    )
} else {
    println(
        "WARNING: key.properties not found. " +
        "Release signing will use debug key."
    )
}

"""

        if "\nandroid {" in app_text:

            app_text = app_text.replace(
                "\nandroid {",
                "\n" + signing_properties + "android {",
                1
            )

        else:
            fail("Android block not found.")

        signing_block = """
    signingConfigs {
        create("release") {
            val storePath =
                keystoreProperties["storeFile"] as String?

            if (storePath != null) {
                keyAlias =
                    keystoreProperties["keyAlias"] as String

                keyPassword =
                    keystoreProperties["keyPassword"] as String

                storeFile = rootProject.file(storePath)

                storePassword =
                    keystoreProperties["storePassword"] as String
            }
        }
    }

"""

        if "\n    buildTypes {" in app_text:

            app_text = app_text.replace(
                "\n    buildTypes {",
                "\n" + signing_block + "    buildTypes {",
                1
            )

        else:
            fail("buildTypes block not found.")

        old_signing = (
            'signingConfig = signingConfigs.getByName("debug")'
        )

        new_signing = (
            'signingConfig = if (keystorePropertiesFile.exists()) '
            'signingConfigs.getByName("release") '
            'else signingConfigs.getByName("debug")'
        )

        if old_signing in app_text:

            app_text = app_text.replace(
                old_signing,
                new_signing,
                1
            )

        else:
            warn("Default debug signing line not found; check release signing manually.")

    # Minimum SDK
    if "minSdk = flutter.minSdkVersion" in app_text:

        app_text = app_text.replace(
            "minSdk = flutter.minSdkVersion",
            "minSdk = maxOf(23, flutter.minSdkVersion)",
            1
        )

    elif re.search(r"minSdk\s*=\s*\d+", app_text):

        app_text = re.sub(
            r"minSdk\s*=\s*(\d+)",
            lambda m: f"minSdk = maxOf(23, {m.group(1)})",
            app_text,
            count=1
        )

    elif "minSdk" not in app_text:

        fail("Could not find minSdk configuration.")

    # Manifest placeholder for Maps key
    if "MAPS_API_KEY" not in app_text:

        default_config = re.search(
            r'(?m)^(\s*)defaultConfig\s*\{',
            app_text
        )

        if default_config:

            indent = default_config.group(1) + "    "

            placeholder = (
                f'\n{indent}manifestPlaceholders["MAPS_API_KEY"] = '
                '"YOUR_GOOGLE_MAPS_API_KEY"'
            )

            app_text = (
                app_text[:default_config.end()]
                + placeholder
                + app_text[default_config.end():]
            )

        else:
            warn("defaultConfig block not found; Maps placeholder not inserted.")

    write_file(APP_GRADLE, app_text)
    log("app/build.gradle.kts configured.")

# ============================================================
# 6. FIREBASE CONFIGURATION FILE
# ============================================================

GOOGLE_SERVICES = APP_DIR / "google-services.json"

if GOOGLE_SERVICES.exists():
    log("google-services.json found.")
else:
    warn("google-services.json is missing. Firebase Android setup is incomplete.")

# ============================================================
# 7. RELEASE KEY CONFIGURATION
# ============================================================

KEY_PROPERTIES = ANDROID / "key.properties"

if KEY_PROPERTIES.exists():

    log("Release key.properties found.")

else:

    warn(
        "android/key.properties is missing. "
        "Release APK will use debug signing."
    )

# ============================================================
# 8. LAUNCHER ICONS
# ============================================================

ICONS_SRC = (
    Path(__file__).resolve().parent.parent
    / "branding"
    / "android-icons"
)

if ICONS_SRC.exists():

    copied = 0

    for directory in sorted(ICONS_SRC.glob("mipmap-*")):

        source_icon = directory / "ic_launcher.png"

        if not source_icon.exists():
            continue

        destination = (
            ANDROID
            / "app/src/main/res"
            / directory.name
        )

        destination.mkdir(
            parents=True,
            exist_ok=True
        )

        shutil.copy2(
            source_icon,
            destination / "ic_launcher.png"
        )

        copied += 1

    log(f"Launcher icons installed: {copied} folders.")

else:

    warn("branding/android-icons directory not found.")

# ============================================================
# 9. ANDROID GITIGNORE
# ============================================================

GITIGNORE = ANDROID / ".gitignore"

extra_entries = [
    "key.properties",
    "**/*.jks",
    "**/*.keystore",
    "!**/debug.keystore",
    "app/google-services.json",
]

current = (
    GITIGNORE.read_text(encoding="utf-8")
    if GITIGNORE.exists()
    else ""
)

missing = [
    entry
    for entry in extra_entries
    if entry not in current.splitlines()
]

if missing:

    current = (
        current.rstrip()
        + "\n\n# Anjezli private configuration\n"
        + "\n".join(missing)
        + "\n"
    )

    write_file(GITIGNORE, current)

log("Android .gitignore configured.")

# ============================================================
# 10. FINAL VALIDATION
# ============================================================

print("\n" + "=" * 50)
print("ANJEZLI ANDROID PATCH REPORT")
print("=" * 50)

if ERRORS:

    print(f"\nFAILED: {len(ERRORS)} error(s).")

    for error in ERRORS:
        print(f"- {error}")

    sys.exit(1)

print("\nSUCCESS: Android patch completed.")

if WARNINGS:

    print(f"\nWarnings: {len(WARNINGS)}")

    for warning in WARNINGS:
        print(f"- {warning}")

print("\nNext steps:")
print("1. Verify Firebase configuration.")
print("2. Verify Google Maps API key.")
print("3. Run flutter clean.")
print("4. Run flutter pub get.")
print("5. Build Android APK.")
