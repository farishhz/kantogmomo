import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../data/models.dart';
import '../data/store.dart';

class NotificationService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static final AppStore _store = AppStore();
  static final Map<String, DateTime> _recent = {};
  static bool _initialized = false;

  static Future<void> init() async {
    if (_initialized) return;
    try {
      const android = AndroidInitializationSettings('@mipmap/launcher_icon');
      await _plugin
          .initialize(
            settings: const InitializationSettings(android: android),
          )
          .timeout(const Duration(seconds: 3));
      if (Platform.isAndroid) {
        final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        await androidPlugin
            ?.createNotificationChannel(
              const AndroidNotificationChannel(
                'kantongmomo_alerts',
                'Server Alerts',
                description: 'Notifikasi status layanan dan server',
                importance: Importance.high,
              ),
            )
            .timeout(const Duration(seconds: 2));
      }
      _initialized = true;
    } catch (_) {
      // Jangan pernah memblokir startup aplikasi jika plugin notifikasi gagal.
    }
  }

  /// Minta izin notifikasi setelah UI aktif (tidak memblokir splash screen).
  static Future<void> requestPermission() async {
    if (!Platform.isAndroid) return;
    try {
      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.requestNotificationsPermission();
    } catch (_) {}
  }

  /// Menampilkan notifikasi sekaligus menyimpannya ke riwayat.
  /// Notifikasi yang sama dalam 15 menit tidak diulang agar tidak spam.
  static Future<void> show(
    int id,
    String title,
    String body, {
    String? server,
  }) async {
    if (!_initialized) await init();
    final key = '$id|$title';
    final last = _recent[key];
    final now = DateTime.now();
    if (last != null && now.difference(last) < const Duration(minutes: 15)) {
      return;
    }
    _recent[key] = now;

    const android = AndroidNotificationDetails(
      'kantongmomo_alerts',
      'Server Alerts',
      channelDescription: 'Notifikasi status layanan dan server',
      importance: Importance.high,
      priority: Priority.high,
      icon: '@mipmap/launcher_icon',
    );
    await _plugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: const NotificationDetails(android: android),
    );
    try {
      await _store.addAlert(
        AlertItem(title: title, body: body, time: now, server: server),
      );
    } catch (_) {}
  }

  static Future<List<AlertItem>> history() => _store.loadAlerts();

  static Future<void> clearHistory() => _store.clearAlerts();
}
