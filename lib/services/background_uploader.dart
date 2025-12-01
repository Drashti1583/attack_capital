import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:hive/hive.dart';
import '../models/audio_chunk.dart';
import 'upload_api.dart';

class BackgroundUploader {
  BackgroundUploader({
    required this.box,
    required this.connectivity,
    required UploadApi uploadApi,
    this.enableLogging = true,
  }) : _uploadApi = uploadApi;

  final Box<AudioChunk> box;
  final Connectivity connectivity;
  final UploadApi _uploadApi;
  final bool enableLogging;

  StreamSubscription? _boxSub;
  StreamSubscription<List<ConnectivityResult>>? _connSub;
  bool _started = false;
  bool _isProcessing = false;

  void start() {
    if (_started) return;
    _started = true;

    _boxSub = box.watch().listen((event) {
      if (enableLogging) {
        print('BackgroundUploader: box changed (key=${event.key}).');
      }
      _processQueue();
    });

    // Listen to List<ConnectivityResult>
    _connSub = connectivity.onConnectivityChanged.listen((results) {
      if (results.any((r) => r != ConnectivityResult.none)) {
        if (enableLogging) {
          print('BackgroundUploader: connectivity restored ($results), processing queue.');
        }
        _processQueue();
      } else {
        if (enableLogging) {
          print('BackgroundUploader: connectivity lost.');
        }
      }
    });

    _processQueue();
  }

  Future<void> _processQueue() async {
    if (_isProcessing) return;
    _isProcessing = true;

    try {
      final chunks = box.values
          .where((c) =>
      c.status == AudioChunkStatus.pending ||
          c.status == AudioChunkStatus.failed)
          .toList();

      for (final chunk in chunks) {
        if (enableLogging) {
          print('BackgroundUploader: processing chunk ${chunk.id} (status=${chunk.status}).');
        }
        await _uploadWithRetry(chunk);
      }
    } finally {
      _isProcessing = false;
    }
  }

  Future<void> _uploadWithRetry(AudioChunk chunk) async {
    var attempt = 0;
    const maxAttempts = 5;

    while (chunk.status != AudioChunkStatus.uploaded && attempt < maxAttempts) {
      attempt++;

      try {
        if (enableLogging) {
          print('BackgroundUploader: attempt $attempt to upload chunk ${chunk.id}.');
        }
        await _setStatus(chunk, AudioChunkStatus.uploading);
        await _uploadApi.uploadChunk(chunk);
        await _setStatus(chunk, AudioChunkStatus.uploaded);

        if (enableLogging) {
          print('BackgroundUploader: successfully uploaded chunk ${chunk.id}.');
        }
      } catch (e) {
        if (enableLogging) {
          print('BackgroundUploader: upload failed for chunk ${chunk.id} (attempt=$attempt): $e');
        }
        await _setStatus(chunk, AudioChunkStatus.failed);
        final delaySeconds = 2 * attempt;
        await Future.delayed(Duration(seconds: delaySeconds));
      }
    }
  }

  Future<void> _setStatus(AudioChunk chunk, AudioChunkStatus status) async {
    chunk.status = status;
    await chunk.save();
  }

  Future<void> dispose() async {
    await _boxSub?.cancel();
    await _connSub?.cancel();
  }
}
