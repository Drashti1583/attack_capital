import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

import '../models/audio_chunk.dart';
import '../services/foreground_task.dart';
import '../services/session_service.dart';

@immutable
class RecordingState {
  final bool isRecording;
  final bool isPaused;
  final String? lastError;
  final double gain;

  const RecordingState({
    required this.isRecording,
    required this.isPaused,
    this.lastError,
    required this.gain,
  });

  const RecordingState.initial()
      : isRecording = false,
        isPaused = false,
        lastError = null,
        gain = 1.0;

  RecordingState copyWith({
    bool? isRecording,
    bool? isPaused,
    String? lastError,
    double? gain,
  }) {
    return RecordingState(
      isRecording: isRecording ?? this.isRecording,
      isPaused: isPaused ?? this.isPaused,
      lastError: lastError ?? this.lastError,
      gain: gain ?? this.gain,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is RecordingState &&
        other.isRecording == isRecording &&
        other.isPaused == isPaused &&
        other.lastError == lastError &&
        other.gain == gain;
  }

  @override
  int get hashCode {
    return Object.hash(isRecording, isPaused, lastError, gain);
  }
}

class RecordingException implements Exception {
  final String message;
  RecordingException(this.message);

  @override
  String toString() => 'RecordingException: $message';
}

class RecordingController extends StateNotifier<RecordingState> {
  RecordingController() : super(const RecordingState.initial()) {
    _initAmplitudeStream();
  }

  final record = AudioRecorder();
  StreamSubscription<Amplitude>? _amplitudeSubscription;
  final StreamController<double> _amplitudeController = StreamController<double>.broadcast();

  Timer? _chunkTimer;
  int _currentChunkIndex = 0;
  String? _currentFilePath;
  String? _currentSessionId;
  StreamSubscription<RecordState>? _recordSub;
  RecordState _recordState = RecordState.stop;

  static const Duration _chunkDuration = Duration(seconds: 5);

  Stream<double> get amplitudeStream => _amplitudeController.stream;

  void _initAmplitudeStream() {
    _amplitudeSubscription?.cancel();
    _amplitudeSubscription = record.onAmplitudeChanged(const Duration(milliseconds: 200)).listen((amp) {
      final value = amp.current;
      const minDb = -60.0;
      final normalized = ((value - minDb) / -minDb).clamp(0.0, 1.0);
      final g = state.gain.clamp(0.2, 3.0);
      _amplitudeController.add((normalized * g).clamp(0.0, 1.0));
    });
  }

  Future<void> _ensureMicrophonePermission() async {
    final status = await Permission.microphone.status;

    if (status.isGranted) {
      return;
    }

    final result = await Permission.microphone.request();

    if (!result.isGranted) {
      throw RecordingException('microphone-permission-denied');
    }
  }

  Future<void> startRecording() async {
    if (state.isRecording) {
      return;
    }

    try {
      await _ensureMicrophonePermission();

      if (!await record.hasPermission()) {
        throw RecordingException('microphone-permission-denied');
      }

      final activeSession = await SessionService.getActiveSession();
      if (activeSession == null) {
        throw RecordingException('no-active-session');
      }

      _currentSessionId = activeSession.id;
      _currentChunkIndex = 0;

      await _startNewChunkRecording();
      _initAmplitudeStream();

      _recordSub = record.onStateChanged().listen((state) {
        _recordState = state;
      });

      _chunkTimer ??= Timer.periodic(_chunkDuration, (_) => _rotateChunk());
      await ForegroundRecordingService.start();

      state = state.copyWith(
        isRecording: true,
        isPaused: false,
        lastError: null,
      );
    } on RecordingException catch (e) {
      state = state.copyWith(lastError: e.message);
      rethrow;
    } catch (e) {
      state = state.copyWith(lastError: e.toString());
      throw RecordingException('recording-start-failed');
    }
  }

  Future<void> stopRecording() async {
    if (!state.isRecording) {
      return;
    }

    try {
      await _finalizeCurrentChunk();
      _chunkTimer?.cancel();
      _chunkTimer = null;
    } catch (_) {}

    state = state.copyWith(
      isRecording: false,
      isPaused: false,
      lastError: null,
    );
  }

  void setGain(double value) {
    state = state.copyWith(gain: value.clamp(0.2, 3.0));
  }

  Future<void> pauseRecording() async {
    if (!state.isRecording || state.isPaused) {
      return;
    }

    try {
      await record.pause();
      state = state.copyWith(isPaused: true);
    } catch (e) {
      state = state.copyWith(lastError: e.toString());
    }
  }

  Future<void> resumeRecording() async {
    if (!state.isRecording || !state.isPaused) {
      return;
    }

    try {
      await record.resume();
      state = state.copyWith(isPaused: false);
    } catch (e) {
      state = state.copyWith(lastError: e.toString());
    }
  }

  @override
  void dispose() {
    _amplitudeSubscription?.cancel();
    _recordSub?.cancel();
    _amplitudeController.close();
    _chunkTimer?.cancel();
    record.dispose();
    super.dispose();
  }
}

final recordingControllerProvider =
    StateNotifierProvider<RecordingController, RecordingState>((ref) {
  return RecordingController();
});

final amplitudeProvider = StreamProvider<double>((ref) {
  final controller = ref.watch(recordingControllerProvider.notifier);
  return controller.amplitudeStream;
});

final audioChunkBoxProvider = Provider<Box<AudioChunk>>((ref) {
  return Hive.box<AudioChunk>('audio_chunks');
});

final audioQueueProvider = StreamProvider<List<AudioChunk>>((ref) async* {
  final box = ref.watch(audioChunkBoxProvider);
  yield box.values.toList();
  await for (final _ in box.watch()) {
    yield box.values.toList();
  }
});

extension on RecordingController {
  Future<void> _startNewChunkRecording() async {
    if (await record.hasPermission()) {
      final dir = await _recordingDirectory();
      _currentChunkIndex++;
      _currentFilePath = p.join(dir.path, 'recording_${_currentSessionId}_${_currentChunkIndex}.m4a');
      
      final config = RecordConfig(
        encoder: AudioEncoder.aacLc,
        bitRate: 128000,
        sampleRate: 44100,
      );
      
      final filePath = _currentFilePath;
      if (filePath != null) {
        await record.start(config, path: filePath);
      } else {
        throw RecordingException('Failed to create file path for recording');
      }
    }
  }

  Future<void> _rotateChunk() async {
    if (!state.isRecording) return;


    try {
      await _finalizeCurrentChunk();
      await _startNewChunkRecording();
    } catch (e) {
      state = state.copyWith(lastError: e.toString());
    }
  }

  Future<void> _finalizeCurrentChunk() async {
    if (_currentFilePath != null) {
      try {
        final path = await record.stop();
        if (path != null) {
          final chunk = AudioChunk(
            id: '${_currentSessionId}_${_currentChunkIndex}',
            sessionId: _currentSessionId!,
            localPath: path,
            index: _currentChunkIndex,
            status: AudioChunkStatus.pending,
          );

          await Hive.box<AudioChunk>('audio_chunks').put(chunk.id, chunk);
        }
      } catch (e) {
        state = state.copyWith(lastError: e.toString());
      } finally {
        _currentFilePath = null;
      }
    }
  }

  Future<Directory> _recordingDirectory() async {
    final dir = await getApplicationDocumentsDirectory();
    final subDir = Directory(p.join(dir.path, 'audio_chunks'));
    if (!await subDir.exists()) {
      await subDir.create(recursive: true);
    }
    return subDir;
  }
}
