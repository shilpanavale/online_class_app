// lib/widgets/participant_tile.dart
import 'package:flutter/material.dart';
import 'package:livekit_client/livekit_client.dart';

class ParticipantTile extends StatefulWidget {
  final Participant participant;
  final bool        isLocal;
  /// When true, always renders the camera track even if a screen share track exists.
  /// Used for the teacher's PiP camera while screen sharing.
  final bool        forceCamera;

  const ParticipantTile({
    super.key,
    required this.participant,
    required this.isLocal,
    this.forceCamera = false,
  });

  @override
  State<ParticipantTile> createState() => _ParticipantTileState();
}

class _ParticipantTileState extends State<ParticipantTile> {
  VideoTrack? _videoTrack;

  @override
  void initState() {
    super.initState();
    _subscribeToVideo();
    widget.participant.addListener(_onParticipantChanged);
  }

  @override
  void dispose() {
    widget.participant.removeListener(_onParticipantChanged);
    super.dispose();
  }

  void _onParticipantChanged() => _subscribeToVideo();

  void _subscribeToVideo() {
    VideoTrack? track;

    for (final pub in widget.participant.videoTrackPublications) {
      if (pub.track == null || pub.muted) continue;

      if (widget.forceCamera) {
        // Only pick camera track
        if (pub.source == TrackSource.camera) {
          track = pub.track as VideoTrack;
          break;
        }
      } else {
        // Prefer live screen share, else camera
        if (pub.source == TrackSource.screenShareVideo) {
          final screenTrack = pub.track as VideoTrack?;
          if (screenTrack != null && !screenTrack.muted) {
            track = screenTrack;
            break;
          }
        }
        if (pub.source == TrackSource.camera && track == null) {
          track = pub.track as VideoTrack;
        }
      }
    }

    if (track != _videoTrack) setState(() => _videoTrack = track);
  }

  @override
  Widget build(BuildContext context) {
    if (_videoTrack == null) {
      return Container(
        color: const Color(0xFF0F0F1A),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 36,
                backgroundColor: const Color(0xFF6C63FF).withOpacity(0.2),
                child: Text(
                  widget.participant.identity.isNotEmpty
                      ? widget.participant.identity[0].toUpperCase()
                      : '?',
                  style: const TextStyle(
                      color: Color(0xFF6C63FF), fontSize: 28, fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(height: 10),
              Text(widget.participant.identity,
                  style: const TextStyle(color: Colors.white54, fontSize: 14)),
              const SizedBox(height: 4),
              const Text('Camera off', style: TextStyle(color: Colors.white24, fontSize: 12)),
            ],
          ),
        ),
      );
    }

    return VideoTrackRenderer(
      _videoTrack!,
      fit: widget.forceCamera
          ? VideoViewFit.cover
          : VideoViewFit.contain,
    );
  }
}
