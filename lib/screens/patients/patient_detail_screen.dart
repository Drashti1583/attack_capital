import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';
import 'package:image_picker/image_picker.dart';

import '../../models/patient.dart';
import '../../models/session.dart';
import '../../services/session_service.dart';
import '../sessions/session_detail_screen.dart';

final sessionsBoxProvider = Provider<Box<Session>>((ref) {
  if (Hive.isBoxOpen('sessions')) {
    return Hive.box<Session>('sessions');
  }
  throw StateError('sessions box not opened');
});

final sessionsForPatientProvider =
    StreamProvider.family<List<Session>, String>((ref, patientId) async* {
  final box = ref.watch(sessionsBoxProvider);
  List<Session> _filter() => box.values
      .where((s) => s.patientId == patientId)
      .toList()
    ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  yield _filter();
  await for (final _ in box.watch()) {
    yield _filter();
  }
});

class PatientDetailScreen extends ConsumerWidget {
  const PatientDetailScreen({super.key, required this.patientId});

  final String patientId;

  Future<void> _startSession(WidgetRef ref) async {
    await SessionService.startSession(sessionId: null, patientId: patientId);
  }

  Future<void> _capturePhoto(BuildContext context) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.camera);
    if (picked == null) return;

    final box = Hive.box<Patient>('patients');
    final patient = box.get(patientId);
    if (patient == null) return;

    // Requires optional photoPath field on Patient model if you choose to persist.
    // For now we just show the image ad-hoc or could add patient.photoPath.
    patient.photoPath = picked.path;
    await patient.save();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final patientsBox = Hive.box<Patient>('patients');
    final patient = patientsBox.get(patientId);
    final sessionsAsync = ref.watch(sessionsForPatientProvider(patientId));

    return Scaffold(
      appBar: AppBar(
        title: Text(patient?.name ?? 'Patient'),
        actions: [
          IconButton(
            icon: const Icon(Icons.camera_alt),
            onPressed: () => _capturePhoto(context),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (patient?.photoPath != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.file(
                    File(patient!.photoPath!),
                    height: 120,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            if (patient != null) ...[
              Text(patient.name,
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(patient.phone,
                  style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: 16),
            ],
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => _startSession(ref),
                child: const Text('Start Session'),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Sessions',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Expanded(
              child: sessionsAsync.when(
                data: (sessions) {
                  if (sessions.isEmpty) {
                    return const Center(child: Text('No sessions yet.'));
                  }
                  return ListView.builder(
                    itemCount: sessions.length,
                    itemBuilder: (context, index) {
                      final session = sessions[index];
                      return ListTile(
                        title: Text('Session ${session.id}'),
                        subtitle: Text(
                          '${session.createdAt.toLocal()}',
                        ),
                        trailing: session.isActive
                            ? const Text('Active',
                                style: TextStyle(color: Colors.green))
                            : const Text('Ended'),
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => SessionDetailScreen(
                                sessionId: session.id,
                                patientId: patientId,
                              ),
                            ),
                          );
                        },
                      );
                    },
                  );
                },
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('Error: $e')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
