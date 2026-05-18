// lib/screens/student_watch_screen.dart
// Automatically shows teacher's screen share when active,
// falls back to camera when not sharing.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:livekit_client/livekit_client.dart';
import '../services/livekit_service.dart';
import '../widgets/participant_tile.dart';
import 'teacher_live_screen.dart' show livekitProvider;

class StudentWatchScreen extends ConsumerStatefulWidget {
  final String roomName;
  final String studentName;

  const StudentWatchScreen({
    super.key,
    required this.roomName,
    required this.studentName,
  });

  @override
  ConsumerState<StudentWatchScreen> createState() => _StudentWatchScreenState();
}

class _StudentWatchScreenState extends ConsumerState<StudentWatchScreen> {
  bool    _connecting = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _joinClass();
  }

  Future<void> _joinClass() async {
    try {
      await ref.read(livekitProvider).connectAsStudent(
        roomName:    widget.roomName,
        studentName: widget.studentName,
      );
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _connecting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lk = ref.watch(livekitProvider);

    if (_connecting) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: Color(0xFF6C63FF)),
              SizedBox(height: 16),
              Text('Joining class…', style: TextStyle(color: Colors.white54)),
            ],
          ),
        ),
      );
    }

    if (_error != null) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, color: Colors.red, size: 48),
                const SizedBox(height: 12),
                Text(_error!, style: const TextStyle(color: Colors.white70), textAlign: TextAlign.center),
                const SizedBox(height: 16),
                TextButton(onPressed: () => context.pop(), child: const Text('Go back')),
              ],
            ),
          ),
        ),
      );
    }

    final teacher = lk.remoteParticipants.isNotEmpty ? lk.remoteParticipants.first : null;

    // Detect if teacher is sharing screen (publication must be live, not just cached)
    final isTeacherSharingScreen = teacher?.isScreenShareEnabled() ?? false;
    final screenTrack = isTeacherSharingScreen && teacher != null
        ? LiveKitService.getScreenTrack(teacher)
        : null;
    final cameraTrack = teacher != null ? LiveKitService.getCameraTrack(teacher) : null;

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            // ── Main view ─────────────────────────────────────────────────
            if (teacher == null)
              // No teacher yet
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 80, height: 80,
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.05),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.hourglass_top, color: Colors.white24, size: 36),
                    ),
                    const SizedBox(height: 16),
                    const Text('Waiting for teacher to start…',
                        style: TextStyle(color: Colors.white38, fontSize: 15)),
                    const SizedBox(height: 6),
                    const Text('You are connected to the room',
                        style: TextStyle(color: Colors.white24, fontSize: 12)),
                  ],
                ),
              )
            else if (isTeacherSharingScreen && screenTrack != null) ...[
              // ── Screen share mode ──────────────────────────────────────
              // Screen share fills the screen
              _TrackView(track: screenTrack, fit: VideoViewFit.contain),

              // Teacher camera in PiP (bottom-left)
              if (cameraTrack != null)
                Positioned(
                  bottom: 80, left: 12,
                  child: _CameraOverlay(track: cameraTrack, name: teacher.identity),
                ),
            ] else ...[
              // ── Camera mode (normal) ───────────────────────────────────
              ParticipantTile(participant: teacher, isLocal: false),
            ],

            // ── Top bar ───────────────────────────────────────────────────
            Positioned(
              top: 12, left: 16, right: 16,
              child: Row(
                children: [
                  if (teacher != null) ...[
                    // LIVE badge
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: Colors.red, borderRadius: BorderRadius.circular(6)),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.circle, color: Colors.white, size: 8),
                          SizedBox(width: 4),
                          Text('LIVE', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Screen share banner
                    if (isTeacherSharingScreen)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.blue.shade700,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.screen_share, color: Colors.white, size: 12),
                            SizedBox(width: 4),
                            Text('Screen',
                                style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Text(widget.roomName,
                        style: const TextStyle(color: Colors.white, fontSize: 14),
                        overflow: TextOverflow.ellipsis),
                  ),
                  // Leave button
                  GestureDetector(
                    onTap: () async {
                      await lk.disconnect();
                      if (context.mounted) context.pop();
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                      decoration: BoxDecoration(
                        color: Colors.red.withOpacity(0.85),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text('Leave',
                          style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500)),
                    ),
                  ),
                ],
              ),
            ),

            // ── Viewer count (bottom-right) ────────────────────────────────
            Positioned(
              bottom: 24, right: 16,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.people, color: Colors.white60, size: 16),
                    const SizedBox(width: 4),
                    Text('${lk.remoteParticipants.length + 1}',
                        style: const TextStyle(color: Colors.white60, fontSize: 13)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Renders any VideoTrack directly ─────────────────────────────────────────
class _TrackView extends StatelessWidget {
  final VideoTrack track;
  final VideoViewFit fit;
  const _TrackView({required this.track, required this.fit});

  @override
  Widget build(BuildContext context) => VideoTrackRenderer(track, fit: fit);
}

// ── Teacher camera PiP shown during screen share ─────────────────────────────
class _CameraOverlay extends StatelessWidget {
  final VideoTrack track;
  final String     name;
  const _CameraOverlay({required this.track, required this.name});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            width: 90, height: 130,
            child: VideoTrackRenderer(
              track,
              fit: VideoViewFit.cover,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: Colors.black54,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(name,
              style: const TextStyle(color: Colors.white70, fontSize: 10),
              overflow: TextOverflow.ellipsis),
        ),
      ],
    );
  }
}
