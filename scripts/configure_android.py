#!/usr/bin/env python3
"""Patch Android generated project for Chronos:
- Stable release keystore signing (from CHRONOS_KEYSTORE_FILE / CHRONOS_KEYSTORE_PASS)
- Health Connect permissions & FlutterFragmentActivity (minSdk 26)
- In-app self-updater MethodChannel + FileProvider + REQUEST_INSTALL_PACKAGES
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

        # Configure stable release signing when CHRONOS_KEYSTORE_FILE is provided in CI
        if fname == "build.gradle.kts" and "CHRONOS_KEYSTORE_FILE" not in txt:
            signing_block = """
    signingConfigs {
        create("release") {
            val ksPath = System.getenv("CHRONOS_KEYSTORE_FILE")
            val ksPass = System.getenv("CHRONOS_KEYSTORE_PASS")
            if (!ksPath.isNullOrBlank() && !ksPass.isNullOrBlank()) {
                storeFile = file(ksPath)
                storePassword = ksPass
                keyAlias = "chronos"
                keyPassword = ksPass
            }
        }
    }
"""
            txt = txt.replace("    buildTypes {", signing_block + "\n    buildTypes {", 1)
            txt = txt.replace(
                'signingConfig = signingConfigs.getByName("debug")',
                'signingConfig = if (!System.getenv("CHRONOS_KEYSTORE_FILE").isNullOrBlank()) signingConfigs.getByName("release") else signingConfigs.getByName("debug")',
            )

        p.write_text(txt, encoding="utf-8")
        print(f"Patched {p}")


def patch_main_activity():
    # health plugin requires FlutterFragmentActivity, and our in-app updater uses a native MethodChannel
    for kt in (ANDROID / "app" / "src" / "main").rglob("MainActivity.kt"):
        pkg_match = re.search(r"package\s+([^\s]+)", kt.read_text(encoding="utf-8"))
        pkg = pkg_match.group(1) if pkg_match else "com.tiasimo.chronos"

        code = f"""package {pkg}

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.MessageDigest

class MainActivity : FlutterFragmentActivity() {{
    private val channelName = "com.tiasimo.chronos/updater"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {{
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler {{ call, result ->
                when (call.method) {{
                    "getPrimaryAbi" -> {{
                        val abi = Build.SUPPORTED_ABIS.firstOrNull() ?: "arm64-v8a"
                        result.success(abi)
                    }}
                    "getUpdateDir" -> {{
                        val dir = File(cacheDir, "updates")
                        if (!dir.exists()) dir.mkdirs()
                        result.success(dir.absolutePath)
                    }}
                    "canInstallPackages" -> {{
                        val ok = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {{
                            packageManager.canRequestPackageInstalls()
                        }} else {{
                            true
                        }}
                        result.success(ok)
                    }}
                    "openInstallSettings" -> {{
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {{
                            val intent = Intent(
                                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                Uri.parse("package:$packageName")
                            ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(intent)
                        }}
                        result.success(true)
                    }}
                    "verifySha256" -> {{
                        val path = call.argument<String>("path") ?: ""
                        val expected = (call.argument<String>("expected") ?: "").lowercase()
                        try {{
                            val digest = MessageDigest.getInstance("SHA-256")
                            File(path).inputStream().use {{ input ->
                                val buf = ByteArray(8192)
                                var read = input.read(buf)
                                while (read != -1) {{
                                    digest.update(buf, 0, read)
                                    read = input.read(buf)
                                }}
                            }}
                            val actual = digest.digest().joinToString("") {{ "%02x".format(it) }}
                            result.success(actual == expected)
                        }} catch (e: Exception) {{
                            result.success(false)
                        }}
                    }}
                    "installApk" -> {{
                        val path = call.argument<String>("path")
                        if (path.isNullOrBlank()) {{
                            result.error("NO_PATH", "APK path missing", null)
                            return@setMethodCallHandler
                        }}
                        try {{
                            val file = File(path)
                            val uri = FileProvider.getUriForFile(
                                this,
                                "$packageName.fileprovider",
                                file
                            )
                            val intent = Intent(Intent.ACTION_VIEW).apply {{
                                setDataAndType(uri, "application/vnd.android.package-archive")
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            }}
                            startActivity(intent)
                            result.success(true)
                        }} catch (e: Exception) {{
                            result.error("INSTALL_ERR", e.message, null)
                        }}
                    }}
                    else -> result.notImplemented()
                }}
            }}
    }}
}}
"""
        kt.write_text(code, encoding="utf-8")
        print(f"Patched {kt} -> FlutterFragmentActivity + Updater MethodChannel")


def patch_launcher_icons():
    if not ICON_SRC.exists():
        print(f"WARNING: {ICON_SRC} not found, skipping custom launcher icons.")
        return
    from PIL import Image, ImageDraw

    res_dir = ANDROID / "app" / "src" / "main" / "res"
    src = Image.open(ICON_SRC).convert("RGBA")

    legacy_sizes = {
        "mipmap-mdpi": 48,
        "mipmap-hdpi": 72,
        "mipmap-xhdpi": 96,
        "mipmap-xxhdpi": 144,
        "mipmap-xxxhdpi": 192,
    }
    fg_sizes = {
        "mipmap-mdpi": 108,
        "mipmap-hdpi": 162,
        "mipmap-xhdpi": 216,
        "mipmap-xxhdpi": 324,
        "mipmap-xxxhdpi": 432,
    }

    bg_color = (8, 12, 24, 255)

    for folder, px in legacy_sizes.items():
        d = res_dir / folder
        d.mkdir(parents=True, exist_ok=True)
        resized = src.resize((px, px), Image.Resampling.LANCZOS)
        resized.save(d / "ic_launcher.png", "PNG")

        mask = Image.new("L", (px, px), 0)
        ImageDraw.Draw(mask).ellipse((0, 0, px - 1, px - 1), fill=255)
        round_img = Image.new("RGBA", (px, px), (0, 0, 0, 0))
        round_img.paste(resized, (0, 0), mask)
        round_img.save(d / "ic_launcher_round.png", "PNG")

    for folder, px in fg_sizes.items():
        d = res_dir / folder
        d.mkdir(parents=True, exist_ok=True)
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
    res_xml = ANDROID / "app" / "src" / "main" / "res" / "xml"
    res_xml.mkdir(parents=True, exist_ok=True)
    (res_xml / "update_paths.xml").write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        "<paths>\n"
        '    <cache-path name="updates" path="updates/"/>\n'
        "</paths>\n",
        encoding="utf-8",
    )

    manifest = ANDROID / "app" / "src" / "main" / "AndroidManifest.xml"
    if not manifest.exists():
        raise FileNotFoundError(manifest)
    txt = manifest.read_text(encoding="utf-8")

    txt = re.sub(r'android:label="[^"]*"', 'android:label="Chronos"', txt, count=1)

    permissions = """
    <uses-permission android:name="android.permission.INTERNET"/>
    <uses-permission android:name="android.permission.REQUEST_INSTALL_PACKAGES"/>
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

    providers_and_alias = """
        <provider
            android:name="androidx.core.content.FileProvider"
            android:authorities="${applicationId}.fileprovider"
            android:exported="false"
            android:grantUriPermissions="true">
            <meta-data
                android:name="android.support.FILE_PROVIDER_PATHS"
                android:resource="@xml/update_paths"/>
        </provider>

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
        txt = txt.replace("</application>", providers_and_alias + "    </application>", 1)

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
