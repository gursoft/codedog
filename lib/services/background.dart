import 'dart:io';

import 'package:flutter_foreground_task/flutter_foreground_task.dart';

/// Android: aktarım sürerken ön plan servisi (bildirim) açar; uygulama arka plana
/// alınsa da sistem işlemi durdurmaz. iOS'ta sistem bunu desteklemez: aktarım
/// kesilirse uygulamaya dönünce kaldığı yerden devam etmek için sorulur.
class BackgroundKeeper {
  static bool _inited = false;

  static void init() {
    if (!Platform.isAndroid || _inited) return;
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'codedog_transfer',
        channelName: 'CodeDog transfers',
        channelImportance: NotificationChannelImportance.LOW,
        priority: NotificationPriority.LOW,
      ),
      iosNotificationOptions: const IOSNotificationOptions(showNotification: false),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.nothing(),
        allowWakeLock: true,
        allowWifiLock: true,
      ),
    );
    _inited = true;
  }

  static Future<void> start(String title, String text) async {
    if (!Platform.isAndroid) return;
    try {
      init();
      final perm = await FlutterForegroundTask.checkNotificationPermission();
      if (perm != NotificationPermission.granted) {
        await FlutterForegroundTask.requestNotificationPermission();
      }
      await FlutterForegroundTask.startService(
        serviceId: 4242,
        notificationTitle: title,
        notificationText: text,
        callback: _startCallback,
      );
    } catch (_) {}
  }

  static void update(String text) {
    if (!Platform.isAndroid) return;
    try {
      FlutterForegroundTask.updateService(notificationText: text);
    } catch (_) {}
  }

  static Future<void> stop() async {
    if (!Platform.isAndroid) return;
    try {
      await FlutterForegroundTask.stopService();
    } catch (_) {}
  }
}

@pragma('vm:entry-point')
void _startCallback() {
  FlutterForegroundTask.setTaskHandler(_IdleHandler());
}

/// Servis yalnızca süreci canlı tutar; aktarımı ana isolate yapar.
class _IdleHandler extends TaskHandler {
  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {}

  @override
  void onRepeatEvent(DateTime timestamp) {}

  @override
  Future<void> onDestroy(DateTime timestamp) async {}
}
