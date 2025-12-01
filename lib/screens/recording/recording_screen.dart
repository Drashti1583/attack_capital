import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:hive/hive.dart';
import 'package:share_plus/share_plus.dart';

import '../../controllers/recording_controller.dart';
import '../../main.dart';
import '../../models/audio_chunk.dart';
import '../../models/patient.dart';
import '../../services/session_service.dart';

class RecordingScreen extends ConsumerWidget {
  const RecordingScreen({super.key});

  Future<void> _handleToggleRecording(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final controller =
        ref.read(recordingControllerProvider.notifier);
    final state = ref.read(recordingControllerProvider);

    if (!state.isRecording) {
      try {
        // Ensure there is an active session before starting recording.
        final activeSession = await SessionService.getActiveSession();
        if (activeSession == null) {
          // Try to use the first available patient from the local Hive box.
          final box = Hive.isBoxOpen('patients')
              ? Hive.box<Patient>('patients')
              : await Hive.openBox<Patient>('patients');

          if (box.values.isEmpty) {
            // No patients exist yet; guide user to create one from the Patients screen.
            await showDialog<void>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text('No patients'),
                content: const Text(
                  'Please create a patient from the Patients screen before starting a recording.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text('OK'),
                  ),
                ],
              ),
            );
            return;
          }

          final patient = box.values.first;
          await SessionService.startSession(patientId: patient.id);
        }

        await controller.startRecording();
        await HapticFeedback.mediumImpact();
      } on RecordingException catch (e) {
        if (e.message == 'microphone-permission-denied') {
          await HapticFeedback.heavyImpact();
          await showDialog<void>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Microphone permission'),
              content: const Text(
                'Microphone permission is required to record audio. '
                'Please enable it in system settings.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('OK'),
                ),
              ],
            ),
          );
        } else if (e.message == 'no-active-session') {
          await HapticFeedback.heavyImpact();
          await showDialog<void>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('No active session'),
              content: const Text(
                'Please create a patient and start a session before recording.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('OK'),
                ),
              ],
            ),
          );
        } else {
          await HapticFeedback.heavyImpact();
          await showDialog<void>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Recording error'),
              content: Text(e.message),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('OK'),
                ),
              ],
            ),
          );
        }
      }
    } else {
      await HapticFeedback.mediumImpact();
      await controller.stopRecording();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loc = AppLocalizations.of(context);
    final recordingState = ref.watch(recordingControllerProvider);
    final amplitudeAsync = ref.watch(amplitudeProvider);
    final chunksAsync = ref.watch(audioQueueProvider);

    final isRecording = recordingState.isRecording;

    final amplitude = amplitudeAsync.maybeWhen(
      data: (value) => value,
      orElse: () => 0.0,
    );

    final barHeight = 20.0 + (amplitude * 100);

    final chunks = chunksAsync.maybeWhen(
      data: (value) => value,
      orElse: () => <AudioChunk>[],
    );
    final pendingCount =
        chunks.where((c) => c.status == AudioChunkStatus.pending).length;
    final uploadingCount =
        chunks.where((c) => c.status == AudioChunkStatus.uploading).length;
    final uploadedCount =
        chunks.where((c) => c.status == AudioChunkStatus.uploaded).length;
    final latestChunkPath = chunks.isNotEmpty ? chunks.last.localPath : '-';

    // Derive a simple mic level label based on amplitude.
    String micLevelLabel;
    if (amplitude < 0.3) {
      micLevelLabel = 'Mic level: Low';
    } else if (amplitude < 0.7) {
      micLevelLabel = 'Mic level: Normal';
    } else {
      micLevelLabel = 'Mic level: High';
    }

    // Choose bar color based on amplitude.
    Color barColor;
    if (amplitude < 0.3) {
      barColor = Colors.greenAccent;
    } else if (amplitude < 0.7) {
      barColor = Colors.orangeAccent;
    } else {
      barColor = Colors.redAccent;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(loc.startRecording),
        actions: [
          IconButton(
            icon: const Icon(Icons.share),
            tooltip: 'Share latest recording path',
            onPressed: latestChunkPath == '-' 
                ? null 
                : () {
                    Share.share('Latest recording: $latestChunkPath');
                  },
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              isRecording ? 'Recording...' : 'Not recording',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 24),
            Container(
              width: double.infinity,
              height: barHeight.clamp(20.0, 140.0),
              decoration: BoxDecoration(
                color: isRecording ? barColor : Colors.grey.shade400,
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            const SizedBox(height: 16),
            Text('Pending: $pendingCount | Uploading: $uploadingCount | Uploaded: $uploadedCount'),
            const SizedBox(height: 4),
            Text(
              'Latest chunk: $latestChunkPath',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Text(
              'Recording continues in background on supported devices.',
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: Colors.grey),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              micLevelLabel,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Mic gain (visual only)',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      Slider(
                        value: recordingState.gain,
                        min: 0.2,
                        max: 3.0,
                        onChanged: (value) {
                          ref
                              .read(recordingControllerProvider.notifier)
                              .setGain(value);
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Semantics(
              button: true,
              label: isRecording ? 'Stop recording' : 'Start recording',
              child: ElevatedButton.icon(
                onPressed: () => _handleToggleRecording(context, ref),
                icon: Icon(isRecording ? Icons.stop : Icons.mic),
                label: Text(isRecording ? 'Stop' : 'Start'),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(200, 56),
                ),
              ),
            ),
            const SizedBox(height: 12),
            FutureBuilder(
              future: SessionService.getActiveSession(),
              builder: (context, snapshot) {
                final active = snapshot.data;
                if (active == null) {
                  return const SizedBox.shrink();
                }
                return TextButton(
                  onPressed: () async {
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('End session?'),
                        content: const Text(
                          'Are you sure you want to end the current session?',
                        ),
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

                    if (recordingState.isRecording) {
                      await ref
                          .read(recordingControllerProvider.notifier)
                          .stopRecording();
                    }
                    await SessionService.endSession(active.id);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Session ended')),
                      );
                    }
                  },
                  child: const Text('End current session'),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
