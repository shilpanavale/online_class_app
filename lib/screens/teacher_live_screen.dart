// lib/screens/teacher_live_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:livekit_client/livekit_client.dart';
import '../services/livekit_service.dart';
import '../widgets/participant_tile.dart';
import '../widgets/joined_students_sheet.dart';

final livekitProvider = ChangeNotifierProvider((ref) => LiveKitService());

class TeacherLiveScreen extends ConsumerStatefulWidget {
  final String roomName;
  final String teacherName;

  const TeacherLiveScreen({
    super.key,
    required this.roomName,
    required this.teacherName,
  });

  @override
  ConsumerState<TeacherLiveScreen> createState() => _TeacherLiveScreenState();
}

class _TeacherLiveScreenState extends ConsumerState<TeacherLiveScreen> {
  bool    _connecting = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _startBroadcast();
  }

  Future<void> _startBroadcast() async {
    try {
      await ref.read(livekitProvider).connectAsTeacher(
        roomName:    widget.roomName,
        teacherName: widget.teacherName,
      );
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _connecting = false);
    }
  }

  Future<void> _handleScreenShare(LiveKitService lk) async {
    try {
      await lk.toggleScreenShare();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Screen share error: $e'),
            backgroundColor: Colors.red.shade800,
          ),
        );
      }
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
              Text('Starting broadcast…', style: TextStyle(color: Colors.white54)),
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

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            // ── Main video area ────────────────────────────────────────────
            // When screen sharing, show screen share full-screen
            // and camera in a small PiP corner.
            if (lk.isSharingScreen) ...[
              // Screen share full-screen (local preview of what students see)
              _ScreenSharePreview(lk: lk),

              // Camera PiP (bottom-left)
              Positioned(
                bottom: 100, left: 16,
                child: _CameraPip(lk: lk),
              ),
            ] else ...[
              // Normal camera full-screen
              if (lk.room?.localParticipant != null)
                ParticipantTile(
                  participant: lk.room!.localParticipant!,
                  isLocal: true,
                  forceCamera: true,
                )
              else
                const Center(
                  child: Icon(Icons.videocam_off, color: Colors.white24, size: 72),
                ),
            ],

            // ── Top bar ────────────────────────────────────────────────────
            Positioned(
              top: 12, left: 16, right: 16,
              child: Row(
                children: [
                  _LiveBadge(),
                  const SizedBox(width: 8),
                  // Screen share indicator
                  if (lk.isSharingScreen) ...[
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
                          Text('Sharing Screen',
                              style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Text(widget.roomName,
                        style: const TextStyle(color: Colors.white, fontSize: 13),
                        overflow: TextOverflow.ellipsis),
                  ),
                  _PillButton(
                    icon: Icons.people,
                    label: '${lk.remoteParticipants.length}',
                    onTap: () => _showStudentsList(context, lk),
                  ),
                ],
              ),
            ),

            // ── Bottom controls ────────────────────────────────────────────
            Positioned(
              bottom: 28, left: 0, right: 0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _ControlBtn(
                    icon:   lk.isMicOn ? Icons.mic : Icons.mic_off,
                    label:  lk.isMicOn ? 'Mute' : 'Unmute',
                    active: lk.isMicOn,
                    onTap:  lk.toggleMic,
                  ),
                  _ControlBtn(
                    icon:   lk.isCameraOn ? Icons.videocam : Icons.videocam_off,
                    label:  lk.isCameraOn ? 'Cam off' : 'Cam on',
                    active: lk.isCameraOn,
                    onTap:  lk.toggleCamera,
                  ),
                  // ── Screen share button ──────────────────────────────────
                  _ControlBtn(
                    icon:     lk.isSharingScreen
                        ? Icons.stop_screen_share
                        : Icons.screen_share,
                    label:    lk.isSharingScreen ? 'Stop Share' : 'Share Screen',
                    active:   !lk.isSharingScreen,
                    isActive: lk.isSharingScreen,   // blue when sharing
                    onTap:    () => _handleScreenShare(lk),
                  ),
                  _ControlBtn(
                    icon:   Icons.people_alt_outlined,
                    label:  'Students',
                    active: true,
                    onTap:  () => _showStudentsList(context, lk),
                  ),
                  _ControlBtn(
                    icon:  Icons.call_end,
                    label: 'End',
                    isEnd: true,
                    onTap: () async {
                      await lk.disconnect();
                      if (context.mounted) context.pop();
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showStudentsList(BuildContext ctx, LiveKitService lk) {
    showModalBottomSheet(
      context: ctx,
      backgroundColor: Colors.transparent,
      builder: (_) => JoinedStudentsSheet(students: lk.joinedStudentNames),
    );
  }
}

// ── Screen share full-screen preview (what teacher is sharing) ─────────────
class _ScreenSharePreview extends StatelessWidget {
  final LiveKitService lk;
  const _ScreenSharePreview({required this.lk});

  @override
  Widget build(BuildContext context) {
    // Find local screen track publication
    final localParticipant = lk.room?.localParticipant;
    if (localParticipant == null) {
      return const Center(child: Icon(Icons.screen_share, color: Colors.white24, size: 72));
    }

    VideoTrack? screenTrack;
    for (final pub in localParticipant.videoTrackPublications) {
      if (pub.source == TrackSource.screenShareVideo && pub.track != null) {
        screenTrack = pub.track as VideoTrack;
        break;
      }
    }

    if (screenTrack == null) {
      return Container(
        color: Colors.black,
        child: const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.screen_share, color: Colors.white38, size: 56),
              SizedBox(height: 12),
              Text('Starting screen share…', style: TextStyle(color: Colors.white38)),
            ],
          ),
        ),
      );
    }

    return VideoTrackRenderer(
      screenTrack,
      fit: VideoViewFit.contain,
    );
  }
}

// ── Camera PiP while screen sharing ────────────────────────────────────────
class _CameraPip extends StatelessWidget {
  final LiveKitService lk;
  const _CameraPip({required this.lk});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: 90,
        height: 130,
        child: lk.room?.localParticipant != null
            ? ParticipantTile(
                participant: lk.room!.localParticipant!,
                isLocal: true,
                forceCamera: true, // show camera even while screen sharing
              )
            : Container(color: Colors.grey.shade900),
      ),
    );
  }
}

// ── Reusable widgets ─────────────────────────────────────────────────────────

class _LiveBadge extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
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
      );
}

class _PillButton extends StatelessWidget {
  final IconData icon;
  final String   label;
  final VoidCallback onTap;
  const _PillButton({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(20)),
          child: Row(children: [
            Icon(icon, color: Colors.white, size: 16),
            const SizedBox(width: 4),
            Text(label, style: const TextStyle(color: Colors.white, fontSize: 13)),
          ]),
        ),
      );
}

class _ControlBtn extends StatelessWidget {
  final IconData icon;
  final String   label;
  final bool     active;
  final bool     isEnd;
  final bool     isActive; // blue highlight (used for screen share active state)
  final VoidCallback onTap;

  const _ControlBtn({
    required this.icon,
    required this.label,
    this.active   = true,
    this.isEnd    = false,
    this.isActive = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bg = isEnd
        ? Colors.red
        : isActive
            ? Colors.blue.shade700
            : active
                ? Colors.white12
                : Colors.red.withOpacity(0.3);

    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: bg,
            child: Icon(icon, color: Colors.white, size: 20),
          ),
          const SizedBox(height: 5),
          Text(label, style: const TextStyle(color: Colors.white60, fontSize: 10)),
        ],
      ),
    );
  }
}
