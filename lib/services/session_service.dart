import 'package:dio/dio.dart';
import 'package:hive/hive.dart';

import '../config/env.dart';
import '../models/session.dart';
import 'auth_service.dart';

class SessionService {
  SessionService._();

  static const _boxName = 'sessions';

  static final Dio _dio = Dio();

  static Future<Box<Session>> _box() async {
    if (Hive.isBoxOpen(_boxName)) {
      return Hive.box<Session>(_boxName);
    }
    return Hive.openBox<Session>(_boxName);
  }

  static Future<Session?> getActiveSession() async {
    final box = await _box();
    for (final session in box.values) {
      if (session.isActive) return session;
    }
    return null;
  }

  static Future<Session> startSession({String? sessionId, required String patientId}) async {
    final box = await _box();
    final existing = await getActiveSession();
    if (existing != null) {
      if (existing.patientId == patientId) {
        return existing;
      }
      // End previous active session if for a different patient.
      existing
        ..isActive = false
        ..endedAt = DateTime.now();
      await existing.save();
    }

    // If no explicit sessionId was provided, create a backend upload session first
    final id = sessionId ?? await _createBackendSession(patientId);
    final session = Session(
      id: id,
      createdAt: DateTime.now(),
      isActive: true,
      patientId: patientId,
    );
    await box.put(id, session);
    return session;
  }

  static Future<String> _createBackendSession(String patientId) async {
    // Ensure Authorization header is set, similar to UploadApi
    final token = await AuthService.getToken();
    if (token != null) {
      _dio.options.headers['Authorization'] = 'Bearer $token';
    }

    final url = '${Env.backendBaseUrl}/v1/upload-session';

    final response = await _dio.post<Map<String, dynamic>>(
      url,
      data: <String, dynamic>{
        'patientId': patientId,
      },
    );

    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception('Failed to create upload session: ${response.statusCode} ${response.data}');
    }

    final data = response.data ?? <String, dynamic>{};
    final sessionId = (data['sessionId'] ?? data['id']) as String?;
    if (sessionId == null || sessionId.isEmpty) {
      throw Exception('Backend upload-session response missing sessionId');
    }
    return sessionId;
  }

  static Future<void> endSession(String sessionId) async {
    final box = await _box();
    final session = box.get(sessionId);
    if (session == null) return;
    session
      ..isActive = false
      ..endedAt = DateTime.now();
    await session.save();
  }
}
