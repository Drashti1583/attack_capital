import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';

@pragma('vm:entry-point')
void startCallback() {
  FlutterForegroundTask.init(
    androidNotificationOptions: AndroidNotificationOptions(
      channelId: 'notification_channel_id',
      channelName: 'Foreground Notification',
      channelDescription: 'This notification appears when recording is in progress',
      channelImportance: NotificationChannelImportance.LOW,
      priority: NotificationPriority.LOW,
    ),
    iosNotificationOptions: const IOSNotificationOptions(
      showNotification: true,
      playSound: false,
    ),
    foregroundTaskOptions: const ForegroundTaskOptions(
      interval: 5000,
    ),
  );
}

@pragma('vm:entry-point')
void callback() {
  FlutterForegroundTask.setTaskHandler(RecordingTaskHandler());
}

class RecordingTaskHandler extends TaskHandler {
  SendPort? _sendPort;
  Timer? _timer;
  bool _isRunning = false;

  @override
  Future<void> onStart(DateTime timestamp, SendPort? sendPort) async {
    _sendPort = sendPort;
    _isRunning = true;
    _startTimer();
  }

  @override
  Future<void> onEvent(DateTime timestamp, SendPort? sendPort) async {
    _sendPort?.send(timestamp);
  }

  @override
  Future<void> onRepeatEvent(DateTime timestamp, SendPort? sendPort) async {
    if (_isRunning) {
      _sendPort?.send(DateTime.now());
    }
  }

  @override
  Future<void> onDestroy(DateTime timestamp, SendPort? sendPort) async {
    _isRunning = false;
    _timer?.cancel();
    _sendPort = null;
  }

  @override
  void onButtonPressed(String id) {
    _sendPort?.send(id);
  }

  @override
  void onNotificationPressed() {
    FlutterForegroundTask.launchApp();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 5), (timer) {
      if (_isRunning) {
        _sendPort?.send(DateTime.now());
      }
    });
  }
}

@pragma('vm:entry-point')
void recordingTaskStartCallback() {
  FlutterForegroundTask.setTaskHandler(RecordingTaskHandler());
}

class ForegroundRecordingService {
  static const _notificationChannelId = 'recording_channel_id';
  static const _notificationChannelName = 'Recording Service';
  static const _notificationChannelDesc = 'Keeps the recording service running';

  static Future<bool> init() async {
    if (kIsWeb) return false;

    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: _notificationChannelId,
        channelName: _notificationChannelName,
        channelDescription: _notificationChannelDesc,
        channelImportance: NotificationChannelImportance.LOW,
        priority: NotificationPriority.LOW,
      ),
      iosNotificationOptions: const IOSNotificationOptions(
        showNotification: true,
        playSound: false,
      ),
      foregroundTaskOptions: const ForegroundTaskOptions(
        interval: 5000,
      ),
    );


    return true;
  }

  static Future<bool> start() async {
    if (kIsWeb) return false;

    try {
      if (Platform.isAndroid) {
        await FlutterForegroundTask.requestNotificationPermission();
        await FlutterForegroundTask.requestIgnoreBatteryOptimization();
      }

      await FlutterForegroundTask.startService(
        notificationTitle: 'Recording in progress',
        notificationText: 'Tap to return to the app',
        callback: callback,
      );

      return true;
    } catch (e) {
      debugPrint('Error starting foreground service: $e');
      return false;
    }
  }

  static Future<bool> isRunning() async {
    if (kIsWeb) return false;
    return FlutterForegroundTask.isRunningService;
  }

  static Future<void> stop() async {
    if (kIsWeb) return;
    await FlutterForegroundTask.stopService();
  }

  static Future<void> updateNotification({
    String? title,
    String? text,
  }) async {
    if (kIsWeb) return;
    try {
      await FlutterForegroundTask.updateService(
        notificationTitle: title,
        notificationText: text,
      );
    } catch (e) {
      debugPrint('Error updating notification: $e');
    }
  }

  static Future<void> minimizeApp() async {
    if (kIsWeb) return;
    try {
      FlutterForegroundTask.minimizeApp();
    } catch (e) {
      debugPrint('Error minimizing app: $e');
    }
  }

}
