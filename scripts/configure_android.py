#!/usr/bin/env python3
"""Patch Android generated project for Chronos:
- Health Connect permissions & FlutterFragmentActivity (minSdk 26)
- Custom Chronos Adaptive Launcher Icon (mipmap-* + mipmap-anydpi-v26)
"""
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parent.parent
ANDROID = ROOT / "android"
ICON_SRC = ROOT / "assets" / "icon" / "chronos_icon.jpg"


def patch_gradle():
    for fname in ("build.gradle.kts", "build.gradle"):
        p = ANDROID / "app" / fname
        if not p.exists():
            continue
        txt = p.read_text(encoding="utf-8")
        txt = re.sub(r"minSdk\s*=\s*flutter\.minSdkVersion", "minSdk = 26", txt)
        txt = re.sub(r"minSdkVersion\s+flutter\.minSdkVersion", "minSdkVersion 26", txt)
        txt = re.sub(r"minSdk\s*=\s*\d+", "minSdk = 26", txt)
        p.write_text(txt, encoding="utf-8")
        print(f"Patched {p}")


def patch_main_activity():
    for kt in (ANDROID / "app" / "src" / "main").rglob("MainActivity.kt"):
        txt = kt.read_text(encoding="utf-8")
        txt = txt.replace(
            "import io.flutter.embedding.android.FlutterActivity",
            "import io.flutter.embedding.android.FlutterFragmentActivity",
        )
        txt = txt.replace(": FlutterActivity()", ": FlutterFragmentActivity()")
        kt.write_text(txt, encoding="utf-8")
        print(f"Patched {kt} -> FlutterFragmentActivity")


def patch_launcher_icons():
    if not ICON_SRC.exists():
        print(f"WARNING: {ICON_SRC} not found, skipping custom launcher icons.")
        return
    from PIL import Image, ImageDraw

    res_dir = ANDROID / "app" / "src" / "main" / "res"
    src = Image.open(ICON_SRC).convert("RGBA")

    # Standard legacy launcher icons (mdpi..xxxhdpi) + round variants
    legacy_sizes = {
        "mipmap-mdpi": 48,
        "mipmap-hdpi": 72,
        "mipmap-xhdpi": 96,
        "mipmap-xxhdpi": 144,
        "mipmap-xxxhdpi": 192,
    }
    # Adaptive icon foregrounds (108dp canvas with centered emblem)
    fg_sizes = {
        "mipmap-mdpi": 108,
        "mipmap-hdpi": 162,
        "mipmap-xhdpi": 216,
        "mipmap-xxhdpi": 324,
        "mipmap-xxxhdpi": 432,
    }

    bg_color = (8, 12, 24, 255)  # #080C18 Chronos night-sky AMOLED

    for folder, px in legacy_sizes.items():
        d = res_dir / folder
        d.mkdir(parents=True, exist_ok=True)
        resized = src.resize((px, px), Image.Resampling.LANCZOS)
        resized.save(d / "ic_launcher.png", "PNG")

        # Round icon for devices that request ic_launcher_round
        mask = Image.new("L", (px, px), 0)
        ImageDraw.Draw(mask).ellipse((0, 0, px - 1, px - 1), fill=255)
        round_img = Image.new("RGBA", (px, px), (0, 0, 0, 0))
        round_img.paste(resized, (0, 0), mask)
        round_img.save(d / "ic_launcher_round.png", "PNG")

    for folder, px in fg_sizes.items():
        d = res_dir / folder
        d.mkdir(parents=True, exist_ok=True)
        # Fit artwork cleanly inside adaptive icon safe zone (76% of 108dp canvas)
        canvas = Image.new("RGBA", (px, px), bg_color)
        inner_px = int(px * 0.78)
        art = src.resize((inner_px, inner_px), Image.Resampling.LANCZOS)
        offset = (px - inner_px) // 2
        canvas.paste(art, (offset, offset), art)
        canvas.save(d / "ic_launcher_foreground.png", "PNG")

    values_dir = res_dir / "values"
    values_dir.mkdir(parents=True, exist_ok=True)
    (values_dir / "ic_launcher_background.xml").write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        "<resources>\n"
        '    <color name="ic_launcher_background">#080C18</color>\n'
        "</resources>\n",
        encoding="utf-8",
    )

    anydpi = res_dir / "mipmap-anydpi-v26"
    anydpi.mkdir(parents=True, exist_ok=True)
    adaptive_xml = (
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <background android:drawable="@color/ic_launcher_background"/>\n'
        '    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>\n'
        "</adaptive-icon>\n"
    )
    (anydpi / "ic_launcher.xml").write_text(adaptive_xml, encoding="utf-8")
    (anydpi / "ic_launcher_round.xml").write_text(adaptive_xml, encoding="utf-8")
    print("Generated custom Chronos adaptive launcher icons.")


def patch_manifest():
    manifest = ANDROID / "app" / "src" / "main" / "AndroidManifest.xml"
    if not manifest.exists():
        raise FileNotFoundError(manifest)
    txt = manifest.read_text(encoding="utf-8")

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
    patch_launcher_icons()
    patch_manifest()
    print("Android configuration complete.")
