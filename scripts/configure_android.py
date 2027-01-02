#!/usr/bin/env python3
"""Patch Android generated project for Chronos v2.0:
- Stable release keystore signing (from CHRONOS_KEYSTORE_FILE / CHRONOS_KEYSTORE_PASS)
- Health Connect permissions & FlutterFragmentActivity (minSdk 26)
- Unified MethodChannel ('com.tiasimo.chronos/native') for:
  * Android Native Monthly Calendar Widget (ChronosMonthWidgetProvider)
  * Local Android Notifications + BOOT_COMPLETED persistence (ChronosReminderReceiver)
  * WhatsApp / Phone external intents & Widget deep-link date
  * In-app self-updater (FileProvider + SHA-256 + REQUEST_INSTALL_PACKAGES)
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


def _detect_pkg_and_dir():
    for kt in (ANDROID / "app" / "src" / "main").rglob("MainActivity.kt"):
        pkg_match = re.search(r"package\s+([^\s]+)", kt.read_text(encoding="utf-8"))
        pkg = pkg_match.group(1) if pkg_match else "com.tiasimo.chronos"
        return pkg, kt.parent
    pkg = "com.tiasimo.chronos"
    d = ANDROID / "app" / "src" / "main" / "kotlin" / "com" / "tiasimo" / "chronos"
    d.mkdir(parents=True, exist_ok=True)
    return pkg, d


def patch_kotlin_sources():
    pkg, kt_dir = _detect_pkg_and_dir()

    # 1. MainActivity.kt (FlutterFragmentActivity + Unified com.tiasimo.chronos/native channel)
    main_kt = f"""package {pkg}

import android.Manifest
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.MessageDigest

class MainActivity : FlutterFragmentActivity() {{
    private val channelName = "com.tiasimo.chronos/native"
    private var pendingLaunchDateIso: String? = null
    private var pendingNotifPermResult: MethodChannel.Result? = null
    private val reqPostNotifications = 4401

    override fun onCreate(savedInstanceState: Bundle?) {{
        super.onCreate(savedInstanceState)
        captureDeepLink(intent)
    }}

    override fun onNewIntent(intent: Intent) {{
        super.onNewIntent(intent)
        setIntent(intent)
        captureDeepLink(intent)
    }}

    private fun captureDeepLink(intent: Intent?) {{
        val dateIso = intent?.getStringExtra("extra_chronos_date")
        if (!dateIso.isNullOrBlank()) {{
            pendingLaunchDateIso = dateIso
        }}
    }}

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {{
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == reqPostNotifications) {{
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingNotifPermResult?.success(granted)
            pendingNotifPermResult = null
        }}
    }}

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {{
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler {{ call, result ->
                when (call.method) {{
                    "updateMonthWidget" -> {{
                        val json = call.argument<String>("json") ?: "{{}}"
                        val prefs = getSharedPreferences("chronos_widget_calendar", Context.MODE_PRIVATE)
                        prefs.edit().putString("snapshot", json).apply()
                        val mgr = AppWidgetManager.getInstance(this)
                        val ids = mgr.getAppWidgetIds(
                            ComponentName(this, ChronosMonthWidgetProvider::class.java)
                        )
                        if (ids.isNotEmpty()) {{
                            val intent = Intent(this, ChronosMonthWidgetProvider::class.java).apply {{
                                action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
                                putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
                            }}
                            sendBroadcast(intent)
                        }}
                        result.success(true)
                    }}
                    "scheduleNotification" -> {{
                        val id = call.argument<Int>("id") ?: 0
                        val title = call.argument<String>("title") ?: "Chronos"
                        val body = call.argument<String>("body") ?: ""
                        val triggerAtMs = (call.argument<Number>("triggerAtMs") ?: 0L).toLong()
                        val dateIso = call.argument<String>("dateIso") ?: ""
                        ChronosReminderReceiver.schedule(this, id, title, body, triggerAtMs, dateIso)
                        result.success(true)
                    }}
                    "cancelNotification" -> {{
                        val id = call.argument<Int>("id") ?: 0
                        ChronosReminderReceiver.cancel(this, id)
                        result.success(true)
                    }}
                    "cancelAllNotifications" -> {{
                        ChronosReminderReceiver.cancelAll(this)
                        result.success(true)
                    }}
                    "requestNotificationPermission" -> {{
                        if (Build.VERSION.SDK_INT >= 33) {{
                            val granted = ContextCompat.checkSelfPermission(
                                this,
                                Manifest.permission.POST_NOTIFICATIONS
                            ) == PackageManager.PERMISSION_GRANTED
                            if (granted) {{
                                result.success(true)
                            }} else {{
                                pendingNotifPermResult = result
                                ActivityCompat.requestPermissions(
                                    this,
                                    arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                                    reqPostNotifications
                                )
                            }}
                        }} else {{
                            result.success(true)
                        }}
                    }}
                    "openUrl" -> {{
                        val url = call.argument<String>("url") ?: ""
                        try {{
                            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url))
                                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(intent)
                            result.success(true)
                        }} catch (e: Exception) {{
                            result.success(false)
                        }}
                    }}
                    "getLaunchDateIso" -> {{
                        val out = pendingLaunchDateIso
                        pendingLaunchDateIso = null
                        result.success(out)
                    }}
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
    (kt_dir / "MainActivity.kt").write_text(main_kt, encoding="utf-8")

    # 2. ChronosReminderReceiver.kt (Local Android Notifications + BOOT_COMPLETED restore)
    reminder_kt = f"""package {pkg}

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import org.json.JSONObject

class ChronosReminderReceiver : BroadcastReceiver() {{
    companion object {{
        const val ACTION_FIRE = "{pkg}.ACTION_FIRE_REMINDER"
        private const val PREFS = "chronos_reminders_prefs"
        private const val CHANNEL_ID = "chronos_reminders"

        fun schedule(
            context: Context,
            id: Int,
            title: String,
            body: String,
            triggerAtMs: Long,
            dateIso: String
        ) {{
            if (triggerAtMs <= System.currentTimeMillis()) return
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val payload = JSONObject().apply {{
                put("title", title)
                put("body", body)
                put("triggerAtMs", triggerAtMs)
                put("dateIso", dateIso)
            }}
            prefs.edit().putString("r_$id", payload.toString()).apply()
            scheduleAlarmOnly(context, id, title, body, triggerAtMs, dateIso)
        }}

        private fun scheduleAlarmOnly(
            context: Context,
            id: Int,
            title: String,
            body: String,
            triggerAtMs: Long,
            dateIso: String
        ) {{
            val intent = Intent(context, ChronosReminderReceiver::class.java).apply {{
                action = ACTION_FIRE
                putExtra("id", id)
                putExtra("title", title)
                putExtra("body", body)
                putExtra("dateIso", dateIso)
            }}
            val pi = PendingIntent.getBroadcast(
                context,
                id,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMs, pi)
        }}

        fun cancel(context: Context, id: Int) {{
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            prefs.edit().remove("r_$id").apply()
            val intent = Intent(context, ChronosReminderReceiver::class.java).apply {{
                action = ACTION_FIRE
            }}
            val pi = PendingIntent.getBroadcast(
                context,
                id,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            am.cancel(pi)
        }}

        fun cancelAll(context: Context) {{
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val keys = prefs.all.keys.toList()
            for (k in keys) {{
                if (k.startsWith("r_")) {{
                    val id = k.removePrefix("r_").toIntOrNull() ?: continue
                    cancel(context, id)
                }}
            }}
            prefs.edit().clear().apply()
        }}
    }}

    override fun onReceive(context: Context, intent: Intent) {{
        if (intent.action == Intent.ACTION_BOOT_COMPLETED) {{
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val now = System.currentTimeMillis()
            for ((k, v) in prefs.all) {{
                if (!k.startsWith("r_") || v !is String) continue
                val id = k.removePrefix("r_").toIntOrNull() ?: continue
                try {{
                    val obj = JSONObject(v)
                    val trigger = obj.optLong("triggerAtMs", 0L)
                    if (trigger > now) {{
                        scheduleAlarmOnly(
                            context,
                            id,
                            obj.optString("title", "Chronos"),
                            obj.optString("body", ""),
                            trigger,
                            obj.optString("dateIso", "")
                        )
                    }}
                }} catch (_: Exception) {{}}
            }}
            return
        }}

        val id = intent.getIntExtra("id", 0)
        val title = intent.getStringExtra("title") ?: "Chronos"
        val body = intent.getStringExtra("body") ?: "Promemoria"
        val dateIso = intent.getStringExtra("dateIso") ?: ""

        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {{
            val ch = NotificationChannel(
                CHANNEL_ID,
                "Promemoria Chronos",
                NotificationManager.IMPORTANCE_HIGH
            )
            nm.createNotificationChannel(ch)
        }}

        val launch = Intent(context, MainActivity::class.java).apply {{
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            if (dateIso.isNotEmpty()) putExtra("extra_chronos_date", dateIso)
        }}
        val contentPi = PendingIntent.getActivity(
            context,
            id,
            launch,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {{
            Notification.Builder(context, CHANNEL_ID)
        }} else {{
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }}
        val notif = builder
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(body)
            .setAutoCancel(true)
            .setContentIntent(contentPi)
            .build()
        nm.notify(id, notif)
    }}
}}
"""
    (kt_dir / "ChronosReminderReceiver.kt").write_text(reminder_kt, encoding="utf-8")

    # 3. ChronosMonthWidgetProvider.kt (Dark-AMOLED Native Android Monthly Calendar Widget)
    widget_kt = f"""package {pkg}

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.widget.RemoteViews
import org.json.JSONObject
import java.util.Calendar
import java.util.Locale

class ChronosMonthWidgetProvider : AppWidgetProvider() {{
    companion object {{
        const val ACTION_PREV = "{pkg}.WIDGET_PREV_MONTH"
        const val ACTION_NEXT = "{pkg}.WIDGET_NEXT_MONTH"
        const val ACTION_TODAY = "{pkg}.WIDGET_TODAY"
        private const val PREFS = "chronos_widget_calendar"

        private val MONTHS_IT = arrayOf(
            "Gennaio", "Febbraio", "Marzo", "Aprile", "Maggio", "Giugno",
            "Luglio", "Agosto", "Settembre", "Ottobre", "Novembre", "Dicembre"
        )

        fun updateWidget(context: Context, mgr: AppWidgetManager, widgetId: Int) {{
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val now = Calendar.getInstance()
            val offset = prefs.getInt("month_offset", 0)
            val cal = Calendar.getInstance().apply {{
                set(Calendar.DAY_OF_MONTH, 1)
                add(Calendar.MONTH, offset)
            }}
            val targetYear = cal.get(Calendar.YEAR)
            val targetMonth = cal.get(Calendar.MONTH)
            val todayIso = String.format(
                Locale.US, "%04d-%02d-%02d",
                now.get(Calendar.YEAR), now.get(Calendar.MONTH) + 1, now.get(Calendar.DAY_OF_MONTH)
            )

            val snapRaw = prefs.getString("snapshot", "{{}}") ?: "{{}}"
            val snap = try {{ JSONObject(snapRaw) }} catch (_: Exception) {{ JSONObject() }}
            val overdueCount = snap.optInt("overdueCount", 0)
            val dayDots = snap.optJSONObject("dayDots")

            val views = RemoteViews(context.packageName, R.layout.widget_chronos_month)
            views.setTextViewText(R.id.widget_month_title, "${{MONTHS_IT[targetMonth]}} $targetYear")
            views.setTextViewText(
                R.id.widget_overdue_badge,
                if (overdueCount > 0) "$overdueCount arretrati" else "Chronos"
            )

            // Pulsanti < , Oggi , >
            views.setOnClickPendingIntent(R.id.widget_btn_prev, navPi(context, ACTION_PREV, 901))
            views.setOnClickPendingIntent(R.id.widget_btn_next, navPi(context, ACTION_NEXT, 902))
            views.setOnClickPendingIntent(R.id.widget_month_title, navPi(context, ACTION_TODAY, 903))

            // Calcolo griglia 7x6 (Lunedì = prima colonna)
            val firstDow = cal.get(Calendar.DAY_OF_WEEK) // Sun=1, Mon=2 .. Sat=7
            val lead = (firstDow + 5) % 7
            val gridCal = (cal.clone() as Calendar).apply {{
                add(Calendar.DAY_OF_MONTH, -lead)
            }}

            for (i in 0 until 42) {{
                val y = gridCal.get(Calendar.YEAR)
                val m = gridCal.get(Calendar.MONTH)
                val d = gridCal.get(Calendar.DAY_OF_MONTH)
                val iso = String.format(Locale.US, "%04d-%02d-%02d", y, m + 1, d)
                val inMonth = (m == targetMonth)
                val isToday = (iso == todayIso)

                val dayId = context.resources.getIdentifier("day_$i", "id", context.packageName)
                val dotId = context.resources.getIdentifier("dot_$i", "id", context.packageName)
                val cellId = context.resources.getIdentifier("cell_$i", "id", context.packageName)

                if (dayId != 0) {{
                    views.setTextViewText(dayId, d.toString())
                    val textColor = when {{
                        isToday -> Color.parseColor("#090D21")
                        inMonth -> Color.parseColor("#DEE1FE")
                        else -> Color.parseColor("#55586E")
                    }}
                    views.setTextColor(dayId, textColor)
                }}

                if (cellId != 0) {{
                    views.setInt(
                        cellId,
                        "setBackgroundResource",
                        if (isToday) R.drawable.widget_day_today_bg else android.R.color.transparent
                    )
                    val openIntent = Intent(context, MainActivity::class.java).apply {{
                        flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                        putExtra("extra_chronos_date", iso)
                    }}
                    val openPi = PendingIntent.getActivity(
                        context,
                        1000 + i,
                        openIntent,
                        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                    )
                    views.setOnClickPendingIntent(cellId, openPi)
                }}

                if (dotId != 0) {{
                    val arr = dayDots?.optJSONArray(iso)
                    if (arr != null && arr.length() > 0) {{
                        val count = minOf(arr.length(), 3)
                        views.setTextViewText(dotId, "•".repeat(count))
                        val firstColor = arr.optInt(0, 0xFF7C83FF.toInt())
                        views.setTextColor(
                            dotId,
                            if (isToday) Color.parseColor("#090D21") else firstColor
                        )
                    }} else {{
                        views.setTextViewText(dotId, "")
                    }}
                }}

                gridCal.add(Calendar.DAY_OF_MONTH, 1)
            }}

            mgr.updateAppWidget(widgetId, views)
        }}

        private fun navPi(context: Context, action: String, reqCode: Int): PendingIntent {{
            val intent = Intent(context, ChronosMonthWidgetProvider::class.java).apply {{
                this.action = action
            }}
            return PendingIntent.getBroadcast(
                context,
                reqCode,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        }}
    }}

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {{
        for (id in appWidgetIds) {{
            updateWidget(context, appWidgetManager, id)
        }}
    }}

    override fun onReceive(context: Context, intent: Intent) {{
        super.onReceive(context, intent)
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val handled = when (intent.action) {{
            ACTION_PREV -> {{
                prefs.edit().putInt("month_offset", prefs.getInt("month_offset", 0) - 1).apply()
                true
            }}
            ACTION_NEXT -> {{
                prefs.edit().putInt("month_offset", prefs.getInt("month_offset", 0) + 1).apply()
                true
            }}
            ACTION_TODAY -> {{
                prefs.edit().putInt("month_offset", 0).apply()
                true
            }}
            else -> false
        }}
        if (handled) {{
            val mgr = AppWidgetManager.getInstance(context)
            val ids = mgr.getAppWidgetIds(ComponentName(context, ChronosMonthWidgetProvider::class.java))
            onUpdate(context, mgr, ids)
        }}
    }}
}}
"""
    (kt_dir / "ChronosMonthWidgetProvider.kt").write_text(widget_kt, encoding="utf-8")
    print(f"Generated MainActivity.kt, ChronosReminderReceiver.kt & ChronosMonthWidgetProvider.kt in {kt_dir}")


def patch_widget_resources():
    res_dir = ANDROID / "app" / "src" / "main" / "res"
    drawable_dir = res_dir / "drawable"
    layout_dir = res_dir / "layout"
    xml_dir = res_dir / "xml"
    for d in (drawable_dir, layout_dir, xml_dir):
        d.mkdir(parents=True, exist_ok=True)

    (drawable_dir / "widget_chronos_bg.xml").write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<shape xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <solid android:color="#EE0E1226"/>\n'
        '    <stroke android:width="1dp" android:color="#26C6C5D6"/>\n'
        '    <corners android:radius="22dp"/>\n'
        '</shape>\n',
        encoding="utf-8",
    )

    (drawable_dir / "widget_day_today_bg.xml").write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<shape xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <solid android:color="#EEC063"/>\n'
        '    <corners android:radius="10dp"/>\n'
        '</shape>\n',
        encoding="utf-8",
    )

    # Genera griglia 6x7 (42 celle) con id cell_i, day_i, dot_i
    rows_xml = []
    idx = 0
    for _r in range(6):
        cells = []
        for _c in range(7):
            cells.append(
                f'        <LinearLayout android:id="@+id/cell_{idx}" '
                f'android:layout_width="0dp" android:layout_height="match_parent" '
                f'android:layout_weight="1" android:orientation="vertical" '
                f'android:gravity="center" android:padding="2dp">\n'
                f'            <TextView android:id="@+id/day_{idx}" '
                f'android:layout_width="wrap_content" android:layout_height="wrap_content" '
                f'android:textSize="12sp" android:textStyle="bold" android:textColor="#DEE1FE"/>\n'
                f'            <TextView android:id="@+id/dot_{idx}" '
                f'android:layout_width="wrap_content" android:layout_height="wrap_content" '
                f'android:textSize="9sp" android:lineSpacingExtra="-3dp" android:textColor="#7C83FF"/>\n'
                f'        </LinearLayout>'
            )
            idx += 1
        rows_xml.append(
            '    <LinearLayout android:layout_width="match_parent" android:layout_height="0dp" '
            'android:layout_weight="1" android:orientation="horizontal">\n'
            + "\n".join(cells)
            + "\n    </LinearLayout>"
        )

    dow_cells = "\n".join(
        f'        <TextView android:layout_width="0dp" android:layout_height="wrap_content" '
        f'android:layout_weight="1" android:gravity="center" android:text="{d}" '
        f'android:textSize="10sp" android:textStyle="bold" android:textColor="#908F9F"/>'
        for d in ("L", "M", "M", "G", "V", "S", "D")
    )

    widget_layout = f"""<?xml version="1.0" encoding="utf-8"?>
<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android"
    android:layout_width="match_parent"
    android:layout_height="match_parent"
    android:orientation="vertical"
    android:background="@drawable/widget_chronos_bg"
    android:padding="12dp">

    <LinearLayout
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:orientation="horizontal"
        android:gravity="center_vertical"
        android:paddingBottom="6dp">

        <TextView
            android:id="@+id/widget_btn_prev"
            android:layout_width="32dp"
            android:layout_height="28dp"
            android:gravity="center"
            android:text="‹"
            android:textSize="18sp"
            android:textStyle="bold"
            android:textColor="#BFC2FF"/>

        <LinearLayout
            android:layout_width="0dp"
            android:layout_height="wrap_content"
            android:layout_weight="1"
            android:orientation="vertical"
            android:gravity="center">

            <TextView
                android:id="@+id/widget_month_title"
                android:layout_width="wrap_content"
                android:layout_height="wrap_content"
                android:text="Chronos"
                android:textSize="14sp"
                android:textStyle="bold"
                android:textColor="#DEE1FE"/>

            <TextView
                android:id="@+id/widget_overdue_badge"
                android:layout_width="wrap_content"
                android:layout_height="wrap_content"
                android:text="Chronos"
                android:textSize="10sp"
                android:textColor="#FFB4AB"/>
        </LinearLayout>

        <TextView
            android:id="@+id/widget_btn_next"
            android:layout_width="32dp"
            android:layout_height="28dp"
            android:gravity="center"
            android:text="›"
            android:textSize="18sp"
            android:textStyle="bold"
            android:textColor="#BFC2FF"/>
    </LinearLayout>

    <LinearLayout
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:orientation="horizontal"
        android:paddingBottom="4dp">
{dow_cells}
    </LinearLayout>

{chr(10).join(rows_xml)}
</LinearLayout>
"""
    (layout_dir / "widget_chronos_month.xml").write_text(widget_layout, encoding="utf-8")

    (xml_dir / "chronos_month_widget_info.xml").write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<appwidget-provider xmlns:android="http://schemas.android.com/apk/res/android"\n'
        '    android:minWidth="250dp"\n'
        '    android:minHeight="250dp"\n'
        '    android:targetCellWidth="4"\n'
        '    android:targetCellHeight="4"\n'
        '    android:minResizeWidth="180dp"\n'
        '    android:minResizeHeight="180dp"\n'
        '    android:updatePeriodMillis="1800000"\n'
        '    android:initialLayout="@layout/widget_chronos_month"\n'
        '    android:resizeMode="horizontal|vertical"\n'
        '    android:widgetCategory="home_screen"/>\n',
        encoding="utf-8",
    )
    print("Generated Monthly Calendar Widget XML layouts & metadata.")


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
    bg_color = (9, 13, 33, 255)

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
        '    <color name="ic_launcher_background">#090D21</color>\n'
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
    <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
    <uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>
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
    if "POST_NOTIFICATIONS" not in txt:
        txt = txt.replace("<application", permissions + "\n    <application", 1)

    rationale_filter = """
            <intent-filter>
                <action android:name="androidx.health.ACTION_SHOW_PERMISSIONS_RATIONALE"/>
            </intent-filter>
"""
    if "ACTION_SHOW_PERMISSIONS_RATIONALE" not in txt:
        txt = txt.replace("</activity>", rationale_filter + "        </activity>", 1)

    components = """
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

        <receiver
            android:name=".ChronosMonthWidgetProvider"
            android:label="Chronos · Calendario Mensile"
            android:exported="true">
            <intent-filter>
                <action android:name="android.appwidget.action.APPWIDGET_UPDATE"/>
            </intent-filter>
            <meta-data
                android:name="android.appwidget.provider"
                android:resource="@xml/chronos_month_widget_info"/>
        </receiver>

        <receiver
            android:name=".ChronosReminderReceiver"
            android:exported="false">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED"/>
            </intent-filter>
        </receiver>
"""
    if "ChronosMonthWidgetProvider" not in txt:
        txt = txt.replace("</application>", components + "    </application>", 1)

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
    patch_kotlin_sources()
    patch_widget_resources()
    patch_launcher_icons()
    patch_manifest()
    print("Android v2.0 configuration complete.")
