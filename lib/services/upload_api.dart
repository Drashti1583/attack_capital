import 'dart:io';

import 'package:dio/dio.dart';

import '../config/env.dart';
import '../models/audio_chunk.dart';
import 'auth_service.dart';

class UploadApi {
  UploadApi({Dio? dio}) : _dio = dio ?? Dio();

  final Dio _dio;

  Future<void> uploadChunk(AudioChunk chunk) async {
    final file = File(chunk.localPath);
    if (!await file.exists()) {
      throw Exception('Chunk file not found at ${chunk.localPath}');
    }

    final size = await file.length();
    final fileName = file.uri.pathSegments.isNotEmpty
        ? file.uri.pathSegments.last
        : 'chunk.m4a';

    await _ensureAuthHeader();

    try {
      final presignResp = await _dio.post<Map<String, dynamic>>(
        '${Env.backendBaseUrl}/v1/get-presigned-url',
        data: {
          'sessionId': chunk.sessionId,
          'chunkId': chunk.id,
          'fileName': fileName,
          'audioFormat': 'm4a',
          'size': size,
        },
      );

      final data = presignResp.data ?? {};
      // Prefer spec-compliant "presignedUrl" key but fall back to legacy "url" if needed.
      final url = (data['presignedUrl'] ?? data['url']) as String?;
      if (url == null || url.isEmpty) {
        throw Exception('Invalid presigned URL');
      }

      final method = (data['method'] as String? ?? 'PUT').toUpperCase();
      final headers = (data['headers'] as Map<String, dynamic>? ?? {});

      // If backend returns a full presigned URL use it directly, otherwise
      // treat it as a relative API path under backendBaseUrl.
      final resolvedUrl = url.startsWith('http')
          ? url
          : '${Env.backendBaseUrl}$url';

      final requestOptions = Options(
        method: method,
        headers: {
          'Content-Type': 'audio/m4a',
          ...headers,
        },
      );

      final stream = file.openRead();

      await _dio.request<void>(
        resolvedUrl,
        data: stream,
        options: requestOptions,
      );
      // Notify backend that the chunk upload has completed successfully.
      try {
        await _dio.post<void>(
          '${Env.backendBaseUrl}/v1/notify-chunk-uploaded',
          data: <String, dynamic>{
            'sessionId': chunk.sessionId,
            'chunkId': chunk.id,
            'index': chunk.index,
          },
        );
      } catch (e) {
        // Log but do not fail the whole upload if notify call fails.
        print('UploadApi: failed to notify uploaded for chunk ${chunk.id}: $e');
      }

      print('Analytics: uploaded chunk ${chunk.id} for session ${chunk.sessionId}, size=$size bytes');
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        // Attempt token refresh once and retry.
        await _handleAuthError();
        await uploadChunk(chunk);
        return;
      }

      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.unknown) {
        // Let caller decide retry based on network issues.
        print('UploadApi: network error for chunk ${chunk.id}: ${e.message}');
        rethrow;
      }

      print('UploadApi: HTTP error for chunk ${chunk.id}: ${e.message}');
      rethrow;
    }
  }

  Future<void> _ensureAuthHeader() async {
    final token = await AuthService.getToken();
    if (token != null) {
      _dio.options.headers['Authorization'] = 'Bearer $token';
    }
  }

  Future<void> _handleAuthError() async {
    final newToken = await AuthService.refreshToken();
    _dio.options.headers['Authorization'] = 'Bearer $newToken';
  }
}
