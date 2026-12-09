import 'camera_profile.dart';

enum ConnectionStatus { connected, connecting, offline }
enum AspectMode { fit, ratio4x3, ratio16x9 }

class CameraState {
  const CameraState({
    this.profiles = const [],
    this.activeIndex = 0,
    this.connection = ConnectionStatus.offline,
    this.isDark = true,
    this.flash = 0,
    this.frameSize = 8,
    this.horizontalMirror = false,
    this.verticalFlip = false,
    this.relayActive = false,
    this.aspectMode = AspectMode.fit,
    this.cameraName = 'My Camera',
    this.cameraIp = '',
    this.lastLatencyMs,
    this.lastError,
    this.initialized = false,
  });

  final List<CameraProfile> profiles;
  final int activeIndex;
  final ConnectionStatus connection;
  final bool isDark;
  final int flash;
  final int frameSize;
  final bool horizontalMirror;
  final bool verticalFlip;
  final bool relayActive;
  final AspectMode aspectMode;
  final String cameraName;
  final String cameraIp;
  final int? lastLatencyMs;
  final String? lastError;
  final bool initialized;

  CameraProfile get activeProfile => CameraProfile(name: cameraName, ip: cameraIp);

  CameraState copyWith({
    List<CameraProfile>? profiles,
    int? activeIndex,
    ConnectionStatus? connection,
    bool? isDark,
    int? flash,
    int? frameSize,
    bool? horizontalMirror,
    bool? verticalFlip,
    bool? relayActive,
    AspectMode? aspectMode,
    String? cameraName,
    String? cameraIp,
    int? lastLatencyMs,
    String? lastError,
    bool clearError = false,
    bool? initialized,
  }) => CameraState(
        profiles: profiles ?? this.profiles,
        activeIndex: activeIndex ?? this.activeIndex,
        connection: connection ?? this.connection,
        isDark: isDark ?? this.isDark,
        flash: flash ?? this.flash,
        frameSize: frameSize ?? this.frameSize,
        horizontalMirror: horizontalMirror ?? this.horizontalMirror,
        verticalFlip: verticalFlip ?? this.verticalFlip,
        relayActive: relayActive ?? this.relayActive,
        aspectMode: aspectMode ?? this.aspectMode,
        cameraName: cameraName ?? this.cameraName,
        cameraIp: cameraIp ?? this.cameraIp,
        lastLatencyMs: lastLatencyMs ?? this.lastLatencyMs,
        lastError: clearError ? null : lastError ?? this.lastError,
        initialized: initialized ?? this.initialized,
      );
}
