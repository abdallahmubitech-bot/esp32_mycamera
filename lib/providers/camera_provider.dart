import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/camera_profile.dart';
import '../models/camera_state.dart';
import '../services/esp32_api_service.dart';

final esp32ApiProvider = Provider<Esp32ApiService>((ref) {
  final service = Esp32ApiService();
  ref.onDispose(service.close);
  return service;
});
final cameraControllerProvider = NotifierProvider<CameraController, CameraState>(CameraController.new);

class CameraController extends Notifier<CameraState> {
  Timer? _healthTimer;

  @override
  CameraState build() {
    ref.onDispose(() => _healthTimer?.cancel());
    unawaited(_restore());
    return const CameraState();
  }

  Esp32ApiService get _api => ref.read(esp32ApiProvider);
  static const _profilesKey = 'campulse.profiles';
  static const _activeKey = 'campulse.activeIndex';
  static const _themeKey = 'campulse.darkMode';

  Future<void> _restore() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_profilesKey);
    var profiles = <CameraProfile>[];
    if (raw != null) {
      try {
        profiles = (jsonDecode(raw) as List)
            .map((e) => CameraProfile.fromJson(Map<String, dynamic>.from(e as Map)))
            .where((profile) => _api.isValidIpv4(profile.ip))
            .toList();
      } catch (_) {
        profiles = [];
      }
    }
    final index = profiles.isEmpty ? 0 : (prefs.getInt(_activeKey)?.clamp(0, profiles.length - 1).toInt() ?? 0);
    state = state.copyWith(
      profiles: profiles,
      activeIndex: index,
      cameraName: profiles.isEmpty ? 'My Camera' : profiles[index].name,
      cameraIp: profiles.isEmpty ? '' : profiles[index].ip,
      isDark: prefs.getBool(_themeKey) ?? true,
      initialized: true,
    );
    _startHealthChecks();
    if (state.cameraIp.isNotEmpty) unawaited(reconnect(silent: true));
  }

  void _startHealthChecks() {
    _healthTimer?.cancel();
    _healthTimer = Timer.periodic(const Duration(seconds: 8), (_) {
      if (state.cameraIp.isNotEmpty) unawaited(reconnect(silent: true));
    });
  }

  Future<void> reconnect({bool silent = false}) async {
    final ip = state.cameraIp;
    if (ip.isEmpty || !_api.isValidIpv4(ip)) {
      state = state.copyWith(connection: ConnectionStatus.offline, lastError: 'Enter a valid camera IP.');
      return;
    }
    final wasConnected = state.connection == ConnectionStatus.connected;
    if (!silent || !wasConnected) {
      state = state.copyWith(connection: ConnectionStatus.connecting, clearError: true);
    }
    try {
      final latency = await _api.checkHealth(ip);
      if (state.cameraIp != ip) return;
      state = state.copyWith(connection: ConnectionStatus.connected, lastLatencyMs: latency, clearError: true);
    } catch (error) {
      if (state.cameraIp != ip) return;
      if (silent && !wasConnected) {
        state = state.copyWith(connection: ConnectionStatus.offline, clearError: true);
      } else {
        state = state.copyWith(
          connection: ConnectionStatus.offline,
          lastError: wasConnected ? 'Connection lost. Check your camera and Wi-Fi.' : error.toString().replaceFirst('Exception: ', ''),
        );
      }
    }
  }

  Future<bool> saveProfile(String name, String ip) async {
    final cleanIp = ip.trim();
    final cleanName = name.trim();
    if (!_api.isValidIpv4(cleanIp) || cleanName.isEmpty) return false;
    final profiles = [...state.profiles];
    final found = profiles.indexWhere((p) => p.ip == cleanIp);
    final next = CameraProfile(name: cleanName, ip: cleanIp);
    final index = found < 0 ? profiles.length : found;
    if (found < 0) {
      profiles.add(next);
    } else {
      profiles[found] = next;
    }
    state = state.copyWith(profiles: profiles, activeIndex: index, cameraName: cleanName, cameraIp: cleanIp);
    await _persist();
    _startHealthChecks();
    unawaited(reconnect());
    return true;
  }

  Future<void> selectProfile(int index) async {
    if (index < 0 || index >= state.profiles.length) return;
    final profile = state.profiles[index];
    state = state.copyWith(activeIndex: index, cameraName: profile.name, cameraIp: profile.ip, relayActive: false);
    await _persist();
    unawaited(reconnect());
  }

  Future<void> removeProfile(int index) async {
    if (index < 0 || index >= state.profiles.length) return;
    final previousActive = state.activeIndex;
    final profiles = [...state.profiles]..removeAt(index);
    final nextIndex = profiles.isEmpty
        ? 0
        : index == previousActive
            ? (index >= profiles.length ? profiles.length - 1 : index)
            : index < previousActive
                ? previousActive - 1
                : previousActive;
    state = state.copyWith(
      profiles: profiles,
      activeIndex: nextIndex,
      cameraName: profiles.isEmpty ? 'My Camera' : profiles[nextIndex].name,
      cameraIp: profiles.isEmpty ? '' : profiles[nextIndex].ip,
      connection: ConnectionStatus.offline,
    );
    await _persist();
    if (state.cameraIp.isNotEmpty) unawaited(reconnect());
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_profilesKey, jsonEncode(state.profiles.map((e) => e.toJson()).toList()));
    await prefs.setInt(_activeKey, state.activeIndex);
  }

  Future<void> toggleTheme() async {
    final value = !state.isDark;
    state = state.copyWith(isDark: value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_themeKey, value);
  }

  void previewFlash(int value) => state = state.copyWith(flash: value.clamp(0, 180).toInt());

  Future<void> setFlash(int value) async {
    final bounded = value.clamp(0, 180).toInt();
    state = state.copyWith(flash: bounded);
    await _sendControl('led_intensity', bounded);
  }

  Future<void> setFrameSize(int value) async {
    state = state.copyWith(frameSize: value);
    await _sendControl('framesize', value);
  }

  Future<void> setMirror(bool value) async {
    state = state.copyWith(horizontalMirror: value);
    await _sendControl('hmirror', value ? 1 : 0);
  }

  Future<void> setFlip(bool value) async {
    state = state.copyWith(verticalFlip: value);
    await _sendControl('vflip', value ? 1 : 0);
  }

  Future<void> toggleRelay() async {
    final previous = state.relayActive;
    final next = !previous;
    state = state.copyWith(relayActive: next);
    try {
      await _sendControl('relay', next ? 1 : 0);
    } catch (_) {
      state = state.copyWith(relayActive: previous);
      rethrow;
    }
  }

  Future<void> _sendControl(String variable, int value) async {
    final ip = state.cameraIp;
    if (ip.isEmpty) {
      state = state.copyWith(lastError: 'Add a camera profile before using controls.');
      throw StateError('Add a camera profile before using controls.');
    }
    try {
      await _api.setControl(ip, variable, value);
      state = state.copyWith(clearError: true);
    } catch (error) {
      state = state.copyWith(lastError: error.toString().replaceFirst('Exception: ', ''));
      rethrow;
    }
  }

  void setAspect(AspectMode mode) => state = state.copyWith(aspectMode: mode);
}
