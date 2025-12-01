import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';
import 'package:share_plus/share_plus.dart';

import '../../controllers/recording_controller.dart';
import '../../models/audio_chunk.dart';
import '../../models/session.dart';
import '../../services/session_service.dart';
import '../recording/recording_screen.dart';

class SessionDetailScreen extends ConsumerWidget {
  const SessionDetailScreen({
    super.key,
    required this.sessionId,
    required this.patientId,
  });

  final String sessionId;
  final String patientId;

  Future<void> _handleEndSession(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('End session?'),
        content: const Text('Are you sure you want to end this session?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('End'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    await SessionService.endSession(sessionId);
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  String _buildSummary(Session session, List<AudioChunk> chunks) {
    final uploaded =
        chunks.where((c) => c.status == AudioChunkStatus.uploaded).length;
    final total = chunks.length;
    return 'Session ID: ${session.id}\n'
        'Patient ID: ${session.patientId}\n'
        'Started: ${session.createdAt.toLocal()}\n'
        'Ended: ${session.endedAt?.toLocal() ?? 'In progress'}\n'
        'Chunks uploaded: $uploaded / $total';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessionsBox = Hive.box<Session>('sessions');
    final session = sessionsBox.get(sessionId);

    final chunksAsync = ref.watch(audioQueueProvider);

    final allChunks = chunksAsync.maybeWhen(
      data: (value) => value,
      orElse: () => <AudioChunk>[],
    );

    final sessionChunks =
        allChunks.where((c) => c.sessionId == sessionId).toList();

    final pending = sessionChunks
        .where((c) => c.status == AudioChunkStatus.pending)
        .length;
    final uploading = sessionChunks
        .where((c) => c.status == AudioChunkStatus.uploading)
        .length;
    final uploaded = sessionChunks
        .where((c) => c.status == AudioChunkStatus.uploaded)
        .length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Session details'),
        actions: [
          if (session != null)
            IconButton(
              icon: const Icon(Icons.share),
              onPressed: () {
                final summary = _buildSummary(session, sessionChunks);
                Share.share(summary, subject: 'Session report ${session.id}');
              },
            ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (session != null) ...[
              Text(
                'Session ID: ${session.id}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text('Started: ${session.createdAt.toLocal()}'),
              if (session.endedAt != null)
                Text('Ended: ${session.endedAt!.toLocal()}'),
              const SizedBox(height: 16),
            ],
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const RecordingScreen(),
                        ),
                      );
                    },
                    child: const Text('Start Recording'),
                  ),
                ),
                const SizedBox(width: 12),
                if (session?.isActive ?? false)
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => _handleEndSession(context),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red,
                      ),
                      child: const Text('End Session'),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            Text(
              'Chunks for this session',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text('Pending: $pending  |  Uploading: $uploading  |  Uploaded: $uploaded'),
            const SizedBox(height: 16),
            Expanded(
              child: ListView.builder(
                itemCount: sessionChunks.length,
                itemBuilder: (context, index) {
                  final chunk = sessionChunks[index];
                  return ListTile(
                    title: Text('Chunk ${chunk.index}'),
                    subtitle: Text(chunk.localPath),
                    trailing: Text(chunk.status.name),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
