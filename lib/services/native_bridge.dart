import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Ponte nativo Android unico (`com.tiasimo.chronos/native`):
/// - Aggiornamento Widget Android Calendario Mensile (`ChronosMonthWidgetProvider`)
/// - Notifiche locali Android (`AlarmManager` + `NotificationManager` + `BOOT_COMPLETED`)
/// - Apertura rapida WhatsApp / Telefono per clienti PT
/// - Lettura data deep-link quando si tocca un giorno dal Widget Calendario
class NativeBridgeService {
  static const _channel = MethodChannel('com.tiasimo.chronos/native');

  Future<void> updateMonthWidget(Map<String, dynamic> snapshot) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('updateMonthWidget', {
        'json': jsonEncode(snapshot),
      });
    } catch (e) {
      debugPrint('updateMonthWidget skipped: $e');
    }
  }

  Future<bool> requestNotificationPermission() async {
    if (!Platform.isAndroid) return false;
    try {
      return (await _channel.invokeMethod<bool>('requestNotificationPermission')) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> scheduleNotification({
    required int id,
    required String title,
    required String body,
    required int triggerAtMs,
    String? dateIso,
  }) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('scheduleNotification', {
        'id': id,
        'title': title,
        'body': body,
        'triggerAtMs': triggerAtMs,
        'dateIso': dateIso ?? '',
      });
    } catch (e) {
      debugPrint('scheduleNotification skipped: $e');
    }
  }

  Future<void> cancelAllNotifications() async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('cancelAllNotifications');
    } catch (_) {}
  }

  Future<void> openWhatsApp(String phone, {String? text}) async {
    final digits = phone.replaceAll(RegExp(r'[^0-9+]'), '').replaceFirst('+', '');
    if (digits.isEmpty) return;
    final query = text != null && text.isNotEmpty ? '?text=${Uri.encodeComponent(text)}' : '';
    await openExternalUrl('https://wa.me/$digits$query');
  }

  Future<void> dialPhone(String phone) async {
    final clean = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (clean.isEmpty) return;
    await openExternalUrl('tel:$clean');
  }

  Future<void> openExternalUrl(String url) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('openUrl', {'url': url});
    } catch (e) {
      debugPrint('openUrl error: $e');
    }
  }

  Future<String?> consumeLaunchDateIso() async {
    if (!Platform.isAndroid) return null;
    try {
      final iso = await _channel.invokeMethod<String>('getLaunchDateIso');
      return (iso != null && iso.isNotEmpty) ? iso : null;
    } catch (_) {
      return null;
    }
  }
}
