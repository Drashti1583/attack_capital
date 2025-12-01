import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phone_state/phone_state.dart';

import '../controllers/recording_controller.dart';

final phoneInterruptionServiceProvider =
    Provider<PhoneInterruptionService>((ref) {
  final controller = ref.read(recordingControllerProvider.notifier);
  final service = PhoneInterruptionService(controller: controller);
  service.start();
  ref.onDispose(service.dispose);
  return service;
});

class PhoneInterruptionService {
  PhoneInterruptionService({required this.controller});

  final RecordingController controller;
  bool _wasRecordingBeforeCall = false;
  StreamSubscription<PhoneState>? _sub;

  void start() {
    if (kIsWeb || !Platform.isAndroid) return;
    _sub = PhoneState.stream.listen((event) async {
      final status = event.status;
      if (status == PhoneStateStatus.CALL_INCOMING ||
          status == PhoneStateStatus.CALL_STARTED) {
        final state = controller.state;
        if (state.isRecording && !state.isPaused) {
          _wasRecordingBeforeCall = true;
          await controller.pauseRecording();
        }
      } else if (status == PhoneStateStatus.CALL_ENDED) {
        if (_wasRecordingBeforeCall) {
          _wasRecordingBeforeCall = false;
          await controller.resumeRecording();
        }
      }
    });
  }

  Future<void> dispose() async {
    await _sub?.cancel();
  }
}
