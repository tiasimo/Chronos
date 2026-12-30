#!/usr/bin/env python3
"""Patch Android generated project for Chronos (Health Connect + Watch Ultra + FragmentActivity)."""
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parent.parent
ANDROID = ROOT / "android"


def patch_gradle():
    for fname in ("build.gradle.kts", "build.gradle"):
        p = ANDROID / "app" / fname
        if not p.exists():
            continue
        txt = p.read_text(encoding="utf-8")
        # Ensure minSdk >= 26 for Android Health Connect
        txt = re.sub(r"minSdk\s*=\s*flutter\.minSdkVersion", "minSdk = 26", txt)
        txt = re.sub(r"minSdkVersion\s+flutter\.minSdkVersion", "minSdkVersion 26", txt)
        txt = re.sub(r"minSdk\s*=\s*\d+", "minSdk = 26", txt)
        p.write_text(txt, encoding="utf-8")
        print(f"Patched {p}")


def patch_main_activity():
    # health plugin requires FlutterFragmentActivity
    for kt in (ANDROID / "app" / "src" / "main").rglob("MainActivity.kt"):
        txt = kt.read_text(encoding="utf-8")
        txt = txt.replace(
            "import io.flutter.embedding.android.FlutterActivity",
            "import io.flutter.embedding.android.FlutterFragmentActivity",
        )
        txt = txt.replace(": FlutterActivity()", ": FlutterFragmentActivity()")
        kt.write_text(txt, encoding="utf-8")
        print(f"Patched {kt} -> FlutterFragmentActivity")


def patch_manifest():
    manifest = ANDROID / "app" / "src" / "main" / "AndroidManifest.xml"
    if not manifest.exists():
        raise FileNotFoundError(manifest)
    txt = manifest.read_text(encoding="utf-8")

    # Set visible app name to Chronos
    txt = re.sub(r'android:label="[^"]*"', 'android:label="Chronos"', txt, count=1)

    permissions = """
    <uses-permission android:name="android.permission.INTERNET"/>
    <uses-permission android:name="android.permission.ACTIVITY_RECOGNITION"/>
    <uses-permission android:name="android.permission.health.READ_STEPS"/>
    <uses-permission android:name="android.permission.health.READ_HEART_RATE"/>
    <uses-permission android:name="android.permission.health.READ_RESTING_HEART_RATE"/>
    <uses-permission android:name="android.permission.health.READ_HEART_RATE_VARIABILITY"/>
    <uses-permission android:name="android.permission.health.READ_OXYGEN_SATURATION"/>
    <uses-permission android:name="android.permission.health.READ_SLEEP"/>
    <uses-permission android:name="android.permission.health.READ_ACTIVE_CALORIES_BURNED"/>
    <uses-permission android:name="android.permission.health.READ_BODY_FAT"/>
"""
    if "READ_HEART_RATE" not in txt:
        txt = txt.replace("<application", permissions + "\n    <application", 1)

    rationale_filter = """
            <intent-filter>
                <action android:name="androidx.health.ACTION_SHOW_PERMISSIONS_RATIONALE"/>
            </intent-filter>
"""
    if "ACTION_SHOW_PERMISSIONS_RATIONALE" not in txt:
        txt = txt.replace("</activity>", rationale_filter + "        </activity>", 1)

    alias = """
        <activity-alias
            android:name="ViewPermissionUsageActivity"
            android:exported="true"
            android:targetActivity=".MainActivity"
            android:permission="android.permission.START_VIEW_PERMISSION_USAGE">
            <intent-filter>
                <action android:name="android.intent.action.VIEW_PERMISSION_USAGE"/>
                <category android:name="android.intent.category.HEALTH_PERMISSIONS"/>
            </intent-filter>
        </activity-alias>
"""
    if "ViewPermissionUsageActivity" not in txt:
        txt = txt.replace("</application>", alias + "    </application>", 1)

    hc_query = '        <package android:name="com.google.android.apps.healthdata"/>'
    if "com.google.android.apps.healthdata" not in txt:
        if "<queries>" in txt:
            txt = txt.replace("<queries>", "<queries>\n" + hc_query, 1)
        else:
            txt = txt.replace(
                "</manifest>",
                f"    <queries>\n{hc_query}\n    </queries>\n</manifest>",
                1,
            )

    manifest.write_text(txt, encoding="utf-8")
    print(f"Patched {manifest}")


if __name__ == "__main__":
    patch_gradle()
    patch_main_activity()
    patch_manifest()
    print("Android configuration complete.")
