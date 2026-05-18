// lib/services/livekit_service.dart
// DEMO VERSION — tokens generated directly in Flutter (no backend needed).
// ⚠️  For production, move token generation to a backend server.

import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_background/flutter_background.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:livekit_client/livekit_client.dart';

class LiveKitService extends ChangeNotifier {
  // ── LiveKit Cloud config ────────────────────────────────────────────────────
  // static const String _livekitUrl = 'wss://YOUR_PROJECT.livekit.cloud';
  // static const String _apiKey = 'YOUR_API_KEY';
  // static const String _apiSecret = 'YOUR_API_SECRET';
  static const String _livekitUrl = 'wss://online-class-i33d407i.livekit.cloud';
  static const String _apiKey = 'APIcPU3VHCMYSjP';
  static const String _apiSecret = 'EogsmocgcwvLxdfrEiM6zAfAeIQRN0NyMZBFFfvmmWvC';
  // ───────────────────────────────────────────────────────────────────────────

  Room? _room;
  LocalVideoTrack? _localVideo;
  LocalAudioTrack? _localAudio;
  LocalVideoTrack? _screenTrack;
  bool _isSharingScreen = false;

  Room? get room => _room;
  bool get isConnected => _room?.connectionState == ConnectionState.connected;
  bool get isSharingScreen => _isSharingScreen;

  List<RemoteParticipant> get remoteParticipants => _room?.remoteParticipants.values.toList() ?? [];

  List<String> get joinedStudentNames => remoteParticipants.map((p) => p.identity).toList();

  bool get isMicOn => !(_localAudio?.muted ?? true);
  bool get isCameraOn => !(_localVideo?.muted ?? true);

  // ── Token generation (pure Dart JWT) ───────────────────────────────────────

  String _buildToken({
    required String roomName,
    required String identity,
    required bool canPublish,
  }) {
    final header = base64UrlEncode(
      utf8.encode(jsonEncode({'alg': 'HS256', 'typ': 'JWT'})),
    ).replaceAll('=', '');

    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final payload = base64UrlEncode(
      utf8.encode(jsonEncode({
        'iss': _apiKey,
        'sub': identity,
        'iat': now,
        'exp': now + 7200,
        'video': {
          'roomJoin': true,
          'room': roomName,
          'canPublish': canPublish,
          'canSubscribe': true,
          'canPublishData': true,
        },
      })),
    ).replaceAll('=', '');

    final signingInput = '$header.$payload';
    final hmac = Hmac(sha256, utf8.encode(_apiSecret));
    final sig = base64UrlEncode(
      hmac.convert(utf8.encode(signingInput)).bytes,
    ).replaceAll('=', '');

    return '$header.$payload.$sig';
  }

  // ── Connect ─────────────────────────────────────────────────────────────────

  Future<void> connectAsTeacher({
    required String roomName,
    required String teacherName,
  }) async {
    final token = _buildToken(roomName: roomName, identity: teacherName, canPublish: true);
    await _connect(token: token);
    await _publishLocalMedia();
  }

  Future<void> connectAsStudent({
    required String roomName,
    required String studentName,
  }) async {
    final token = _buildToken(roomName: roomName, identity: studentName, canPublish: false);
    await _connect(token: token);
  }

  Future<void> _connect({required String token}) async {
    _room = Room();
    _room!.addListener(_onRoomUpdate);
    await _room!.connect(
      _livekitUrl,
      token,
      roomOptions: const RoomOptions(adaptiveStream: true, dynacast: true),
    );
    notifyListeners();
  }

  // ── Camera + mic publish ────────────────────────────────────────────────────

  Future<void> _publishLocalMedia() async {
    _localVideo = await LocalVideoTrack.createCameraTrack(
      const CameraCaptureOptions(
        cameraPosition: CameraPosition.front,
        params: VideoParametersPresets.h720_169,
      ),
    );
    _localAudio = await LocalAudioTrack.create(
      const AudioCaptureOptions(noiseSuppression: true),
    );
    await _room!.localParticipant?.publishVideoTrack(_localVideo!);
    await _room!.localParticipant?.publishAudioTrack(_localAudio!);
    notifyListeners();
  }

  // ── Screen sharing ──────────────────────────────────────────────────────────

  /// Android 14+ requires a media-projection foreground service before capture.
  Future<void> _prepareAndroidScreenShare() async {
    if (!lkPlatformIs(PlatformType.android)) return;

    final hasCapturePermission = await Helper.requestCapturePermission();
    if (!hasCapturePermission) {
      throw StateError('Screen capture permission was denied');
    }

    Future<void> enableForegroundService([bool isRetry = false]) async {
      try {
        var hasPermissions = await FlutterBackground.hasPermissions;
        if (!isRetry) {
          const androidConfig = FlutterBackgroundAndroidConfig(
            notificationTitle: 'Screen sharing',
            notificationText: 'Online Class is sharing your screen.',
            notificationImportance: AndroidNotificationImportance.normal,
            notificationIcon: AndroidResource(name: 'ic_launcher', defType: 'mipmap'),
          );
          hasPermissions = await FlutterBackground.initialize(androidConfig: androidConfig);
        }
        if (hasPermissions && !FlutterBackground.isBackgroundExecutionEnabled) {
          await FlutterBackground.enableBackgroundExecution();
        }
      } catch (_) {
        if (!isRetry) {
          await Future<void>.delayed(const Duration(seconds: 1), () => enableForegroundService(true));
        } else {
          rethrow;
        }
      }
    }

    await enableForegroundService();
  }

  Future<void> _teardownAndroidScreenShare() async {
    if (!lkPlatformIs(PlatformType.android)) return;
    if (FlutterBackground.isBackgroundExecutionEnabled) {
      await FlutterBackground.disableBackgroundExecution();
    }
  }

  /// Starts screen share. On Android this triggers the system overlay dialog.
  /// On iOS it requires a Broadcast Extension (see README for setup).
  Future<void> startScreenShare() async {
    if (_isSharingScreen) return;
    await _prepareAndroidScreenShare();
    _screenTrack = await LocalVideoTrack.createScreenShareTrack(
      const ScreenShareCaptureOptions(
        useiOSBroadcastExtension: true,
        params: VideoParametersPresets.screenShareH1080FPS15,
      ),
    );
    await _room!.localParticipant?.publishVideoTrack(
      _screenTrack!,
      publishOptions: const VideoPublishOptions(
        videoEncoding: VideoEncoding(maxBitrate: 3000000, maxFramerate: 15),
        simulcast: false,
      ),
    );
    _isSharingScreen = true;
    notifyListeners();
  }

  Future<void> stopScreenShare() async {
    if (!_isSharingScreen) return;
    // Unpublish so remote clients remove the screen track (stop() alone leaves a stale publication).
    await _room?.localParticipant?.setScreenShareEnabled(false);
    _screenTrack = null;
    _isSharingScreen = false;
    await _teardownAndroidScreenShare();
    notifyListeners();
  }

  Future<void> toggleScreenShare() => _isSharingScreen ? stopScreenShare() : startScreenShare();

  // ── Track helpers (used by student screen) ──────────────────────────────────

  /// Screen-share track from a remote participant, if actively published.
  static VideoTrack? getScreenTrack(RemoteParticipant p) {
    if (!p.isScreenShareEnabled()) return null;
    final pub = p.getTrackPublicationBySource(TrackSource.screenShareVideo);
    final track = pub?.track;
    if (track == null || pub!.muted || track.muted) return null;
    return track as VideoTrack;
  }

  /// Camera track from a remote participant, if active.
  static VideoTrack? getCameraTrack(RemoteParticipant p) {
    for (final pub in p.videoTrackPublications) {
      if (pub.source == TrackSource.camera && pub.track != null && !pub.muted) {
        return pub.track as VideoTrack;
      }
    }
    return null;
  }

  // ── Controls ────────────────────────────────────────────────────────────────

  Future<void> toggleMic() async {
    final track = _localAudio;
    if (track == null) return;
    if (track.muted) {
      await track.unmute();
    } else {
      await track.mute();
    }
    notifyListeners();
  }

  Future<void> toggleCamera() async {
    final track = _localVideo;
    if (track == null) return;
    if (track.muted) {
      await track.unmute();
    } else {
      await track.mute();
    }
    notifyListeners();
  }
  // ── Disconnect ──────────────────────────────────────────────────────────────

  Future<void> disconnect() async {
    if (_isSharingScreen) {
      await _room?.localParticipant?.setScreenShareEnabled(false);
    }
    await _localVideo?.stop();
    await _localAudio?.stop();
    await _room?.disconnect();
    _room?.removeListener(_onRoomUpdate);
    _room = null;
    _localVideo = null;
    _localAudio = null;
    _screenTrack = null;
    _isSharingScreen = false;
    notifyListeners();
  }

  void _onRoomUpdate() => notifyListeners();

  @override
  void dispose() {
    disconnect();
    super.dispose();
  }
}
