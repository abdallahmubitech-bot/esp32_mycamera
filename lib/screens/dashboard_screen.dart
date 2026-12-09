import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gal/gal.dart';

import '../models/camera_state.dart';
import '../providers/camera_provider.dart';
import '../widgets/status_pill.dart';
import '../widgets/video_viewport.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});
  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  Timer? _flashDebounce;
  bool _expanded = true;
  bool _capturing = false;
  bool _shutter = false;
  bool _fullscreen = false;
  int _streamRetryKey = 0;

  @override
  void dispose() {
    _flashDebounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(cameraControllerProvider);
    ref.listen<String?>(cameraControllerProvider.select((s) => s.lastError), (previous, next) {
      if (next != null && next != previous && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(next), duration: const Duration(seconds: 3)));
      }
    });
    if (!state.initialized) {
      return const Scaffold(body: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.radar_rounded, size: 42, color: Color(0xFF00D8E9)),
        SizedBox(height: 14),
        Text('CamPulse', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        SizedBox(height: 16),
        SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
      ])));
    }
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= 850 || (MediaQuery.orientationOf(context) == Orientation.landscape && size.width > 600);
    return Scaffold(
      body: SafeArea(child: LayoutBuilder(builder: (context, constraints) => wide
          ? _wideLayout(state)
          : _portraitLayout(state, constraints.maxHeight))),
    );
  }

  Widget _portraitLayout(CameraState state, double maxHeight) => Column(children: [
        _header(state),
        Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(16, 5, 16, 20), children: [
          SizedBox(height: (maxHeight * .42).clamp(230, 380).toDouble(), child: _video(state)),
          const SizedBox(height: 16),
          _quickActions(state),
          const SizedBox(height: 13),
          _controlPanel(state),
          const SizedBox(height: 14),
          _networkFootnote(state),
        ])),
      ]);

  Widget _wideLayout(CameraState state) => Column(children: [
        _header(state),
        Expanded(child: Padding(padding: const EdgeInsets.fromLTRB(20, 4, 20, 20), child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(flex: 7, child: _video(state)),
            const SizedBox(width: 18),
            SizedBox(width: 340, child: ListView(children: [
              _quickActions(state), const SizedBox(height: 13), _controlPanel(state),
              const SizedBox(height: 13), _networkFootnote(state),
            ])),
          ],
        ))),
      ]);

  Widget _header(CameraState state) {
    final compact = MediaQuery.sizeOf(context).width < 650;
    final brand = Row(mainAxisSize: MainAxisSize.min, children: [
      Container(width: 38, height: 38, decoration: BoxDecoration(color: const Color(0xFF00D8E9).withOpacity(.12), borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.radar_rounded, color: Color(0xFF00D8E9), size: 22)),
      const SizedBox(width: 10),
      const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('CamPulse', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, letterSpacing: -.3)),
        Text('CAMERA MONITOR', style: TextStyle(fontSize: 9, letterSpacing: 1.35, fontWeight: FontWeight.w700, color: Color(0xFF8390A5))),
      ]),
    ]);
    if (compact) {
      return Padding(padding: const EdgeInsets.fromLTRB(16, 10, 12, 10), child: Column(children: [
        Row(children: [brand, const Spacer(), StatusPill(status: state.connection, latency: state.lastLatencyMs), const SizedBox(width: 5), IconButton(tooltip: 'Settings', onPressed: _showSettings, icon: const Icon(Icons.tune_rounded, size: 19))]),
        const SizedBox(height: 8),
        Row(children: [Expanded(child: _profileSelector(state)), IconButton(tooltip: 'Reconnect', onPressed: () => ref.read(cameraControllerProvider.notifier).reconnect(), icon: const Icon(Icons.refresh_rounded, size: 19))]),
      ]));
    }
    return Padding(padding: const EdgeInsets.fromLTRB(18, 12, 16, 13), child: Row(children: [
      brand,
      const SizedBox(width: 20),
      Expanded(child: _profileSelector(state)),
      const SizedBox(width: 10),
      StatusPill(status: state.connection, latency: state.lastLatencyMs),
      const SizedBox(width: 3),
      IconButton(tooltip: 'Reconnect', onPressed: () => ref.read(cameraControllerProvider.notifier).reconnect(), icon: const Icon(Icons.refresh_rounded, size: 19)),
      IconButton(tooltip: 'Settings', onPressed: _showSettings, icon: const Icon(Icons.tune_rounded, size: 19)),
    ]));
  }

  Widget _profileSelector(CameraState state) => InkWell(
        borderRadius: BorderRadius.circular(14), onTap: () => _showProfiles(state),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 280),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: Theme.of(context).dividerColor)),
          child: Row(children: [
            const Icon(Icons.videocam_rounded, size: 17, color: Color(0xFF00D8E9)),
            const SizedBox(width: 8),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(state.cameraName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              Text(state.cameraIp.isEmpty ? 'Add camera IP' : state.cameraIp, style: const TextStyle(fontSize: 10, color: Color(0xFF8390A5), fontFeatures: [FontFeature.tabularFigures()])),
            ])),
            const Icon(Icons.expand_more_rounded, size: 16, color: Color(0xFF8390A5)),
          ]),
        ),
      );

  Widget _video(CameraState state) => Stack(children: [
        Positioned.fill(child: VideoViewport(
          ip: state.cameraIp,
          connected: state.connection == ConnectionStatus.connected,
          frameSize: state.frameSize,
          aspectMode: state.aspectMode,
          onFullscreen: _toggleFullscreen,
          retryKey: _streamRetryKey,
          onRetry: () => setState(() => _streamRetryKey++),
        )),
        if (_shutter) Positioned.fill(child: IgnorePointer(child: AnimatedOpacity(
          opacity: _shutter ? .8 : 0,
          duration: const Duration(milliseconds: 110),
          child: Container(color: Colors.white),
        ))),
      ]);

  Widget _quickActions(CameraState state) => Container(
        padding: const EdgeInsets.all(14), decoration: _cardDecoration(context),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const _SectionHeading(title: 'QUICK CONTROLS', icon: Icons.bolt_rounded),
          const SizedBox(height: 13),
          Row(children: [
            Expanded(child: _ActionButton(icon: Icons.photo_camera_outlined, label: _capturing ? 'Saving…' : 'Snapshot', accent: const Color(0xFF00D8E9), onTap: _capturing ? null : () => _capture(state))),
            const SizedBox(width: 7),
            Expanded(child: _ActionButton(icon: state.flash > 0 ? Icons.flash_on_rounded : Icons.flash_off_rounded, label: state.flash > 0 ? 'Flash on' : 'Flash off', accent: const Color(0xFFFFB547), onTap: () {
              HapticFeedback.lightImpact();
              ref.read(cameraControllerProvider.notifier).setFlash(state.flash > 0 ? 0 : 90).catchError((_) {});
            })),
            const SizedBox(width: 7),
            Expanded(child: _ActionButton(icon: Icons.fullscreen_rounded, label: 'Fullscreen', accent: const Color(0xFF10B981), onTap: _toggleFullscreen)),
          ]),
        ]),
      );

  Widget _controlPanel(CameraState state) => Container(
        decoration: _cardDecoration(context),
        child: Column(children: [
          InkWell(onTap: () => setState(() => _expanded = !_expanded), borderRadius: BorderRadius.circular(20), child: Padding(
            padding: const EdgeInsets.fromLTRB(15, 15, 12, 15),
            child: Row(children: [
              const Icon(Icons.settings_input_component_rounded, size: 17, color: Color(0xFF10B981)),
              const SizedBox(width: 9),
              const Expanded(child: Text('Camera & hardware', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700))),
              Icon(_expanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded, color: const Color(0xFF8390A5)),
            ]),
          )),
          if (_expanded) ...[
            Divider(height: 1, color: Theme.of(context).dividerColor),
            Padding(padding: const EdgeInsets.fromLTRB(15, 13, 15, 15), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [const _MiniLabel('FLASH INTENSITY'), const Spacer(), Text('${state.flash} / 180', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, fontFeatures: [FontFeature.tabularFigures()]))]),
              Slider(value: state.flash.toDouble(), min: 0, max: 180, divisions: 36, activeColor: const Color(0xFFFFB547), onChanged: (value) {
                final amount = value.round();
                ref.read(cameraControllerProvider.notifier).previewFlash(amount);
                _flashDebounce?.cancel();
                _flashDebounce = Timer(const Duration(milliseconds: 280), () => ref.read(cameraControllerProvider.notifier).setFlash(amount).catchError((_) {}));
              }),
              const SizedBox(height: 6),
              Row(children: [const _MiniLabel('STREAM RESOLUTION'), const Spacer(), _ResolutionSelect(value: state.frameSize, onChanged: (v) => ref.read(cameraControllerProvider.notifier).setFrameSize(v).catchError((_) {}))]),
              const SizedBox(height: 13),
              Row(children: [
                Expanded(child: _ToggleTile(title: 'Mirror', icon: Icons.flip_rounded, value: state.horizontalMirror, onChanged: (v) { HapticFeedback.lightImpact(); ref.read(cameraControllerProvider.notifier).setMirror(v).catchError((_) {}); })),
                const SizedBox(width: 8),
                Expanded(child: _ToggleTile(title: 'Flip', icon: Icons.flip_camera_android_rounded, value: state.verticalFlip, onChanged: (v) { HapticFeedback.lightImpact(); ref.read(cameraControllerProvider.notifier).setFlip(v).catchError((_) {}); })),
              ]),
              const SizedBox(height: 13),
              Row(children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const _MiniLabel('VIEW RATIO'), const SizedBox(height: 7), _AspectSelector(value: state.aspectMode, onChanged: ref.read(cameraControllerProvider.notifier).setAspect)])),
                const SizedBox(width: 10),
                _RelayButton(active: state.relayActive, onTap: () async {
                  HapticFeedback.lightImpact();
                  try {
                    await ref.read(cameraControllerProvider.notifier).toggleRelay();
                    if (mounted) _toast(state.relayActive ? 'Relay deactivated' : 'Relay triggered');
                  } catch (_) {}
                }),
              ]),
            ])),
          ],
        ]),
      );

  Widget _networkFootnote(CameraState state) => Padding(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2), child: Row(children: [
        Icon(Icons.wifi_rounded, size: 14, color: Theme.of(context).colorScheme.secondary),
        const SizedBox(width: 7),
        Expanded(child: Text(state.cameraIp.isEmpty ? 'Connect to the same Wi-Fi as your ESP32-CAM.' : 'Local network  ·  ${state.cameraIp}', style: const TextStyle(fontSize: 10, color: Color(0xFF8390A5)))),
        if (state.lastLatencyMs != null && state.connection == ConnectionStatus.connected) Text('${state.lastLatencyMs} ms', style: const TextStyle(fontSize: 10, color: Color(0xFF8390A5), fontFeatures: [FontFeature.tabularFigures()])),
      ]));

  Future<void> _capture(CameraState state) async {
    if (state.cameraIp.isEmpty) { _toast('Add a camera profile first.'); return; }
    setState(() => _capturing = true);
    HapticFeedback.lightImpact();
    setState(() => _shutter = true);
    Future.delayed(const Duration(milliseconds: 150), () { if (mounted) setState(() => _shutter = false); });
    try {
      final bytes = await ref.read(esp32ApiProvider).capture(state.cameraIp);
      if (!mounted) return;
      await showDialog<void>(context: context, builder: (_) => _SnapshotDialog(bytes: bytes, onSave: () => _saveImage(bytes)));
    } catch (error) {
      if (mounted) _toast('Snapshot failed: ${error.toString().replaceFirst('Exception: ', '')}');
    } finally {
      if (mounted) setState(() => _capturing = false);
    }
  }

  Future<void> _saveImage(Uint8List bytes) async {
    try {
      final access = await Gal.requestAccess();
      if (!access) { if (mounted) _toast('Photo permission is needed to save snapshots.'); return; }
      await Gal.putImageBytes(bytes, name: 'campulse_${DateTime.now().millisecondsSinceEpoch}');
      if (mounted) { Navigator.of(context).pop(); _toast('Snapshot saved to your gallery.'); }
    } catch (error) {
      if (mounted) _toast('Could not save image: $error');
    }
  }

  Future<void> _toggleFullscreen() async {
    if (!_fullscreen) {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      await SystemChrome.setPreferredOrientations(const [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
    } else {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      await SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    }
    if (mounted) setState(() => _fullscreen = !_fullscreen);
  }

  @override
  void deactivate() {
    if (_fullscreen) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      SystemChrome.setPreferredOrientations(DeviceOrientation.values);
      _fullscreen = false;
    }
    super.deactivate();
  }

  Future<void> _showProfiles(CameraState state) async {
    await showModalBottomSheet<void>(context: context, isScrollControlled: true, backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheetContext) => SafeArea(child: Padding(
        padding: EdgeInsets.fromLTRB(20, 12, 20, MediaQuery.viewInsetsOf(sheetContext).bottom + 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Center(child: Container(width: 36, height: 4, decoration: BoxDecoration(color: Colors.grey.withOpacity(.35), borderRadius: BorderRadius.circular(4)))),
          const SizedBox(height: 18),
          Row(children: [const Expanded(child: Text('Camera profiles', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800))), TextButton.icon(onPressed: () { Navigator.pop(sheetContext); _editProfile(); }, icon: const Icon(Icons.add_rounded, size: 18), label: const Text('Add'))]),
          if (state.profiles.isEmpty)
            const Padding(padding: EdgeInsets.symmetric(vertical: 22), child: Center(child: Text('No saved cameras yet. Add your first profile.', style: TextStyle(color: Color(0xFF8390A5)))))
          else
            ...state.profiles.asMap().entries.map((entry) => ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(backgroundColor: const Color(0xFF00D8E9).withOpacity(.12), child: const Icon(Icons.videocam_rounded, color: Color(0xFF00AABB))),
              title: Text(entry.value.name, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(entry.value.ip, style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()])),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                if (entry.key == state.activeIndex) const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981)),
                IconButton(tooltip: 'Remove profile', onPressed: () async { await ref.read(cameraControllerProvider.notifier).removeProfile(entry.key); if (sheetContext.mounted) Navigator.pop(sheetContext); }, icon: const Icon(Icons.delete_outline_rounded, size: 19)),
              ]),
              onTap: () async { await ref.read(cameraControllerProvider.notifier).selectProfile(entry.key); if (sheetContext.mounted) Navigator.pop(sheetContext); },
            )),
        ]),
      )),
    );
  }

  Future<void> _editProfile() async {
    final current = ref.read(cameraControllerProvider);
    final nameController = TextEditingController(text: current.cameraIp.isEmpty ? '' : current.cameraName);
    final ipController = TextEditingController(text: current.cameraIp);
    final formKey = GlobalKey<FormState>();
    await showDialog<void>(context: context, builder: (dialogContext) => AlertDialog(
      title: const Text('Add camera profile'),
      content: Form(key: formKey, child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextFormField(controller: nameController, decoration: const InputDecoration(labelText: 'Camera name', hintText: 'Front Gate'), validator: (v) => v == null || v.trim().isEmpty ? 'Enter a name' : null),
        const SizedBox(height: 10),
        TextFormField(controller: ipController, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Local IP address', hintText: '192.168.1.45', prefixIcon: Icon(Icons.wifi_rounded)), validator: (v) => v == null || !ref.read(esp32ApiProvider).isValidIpv4(v) ? 'Enter a valid IPv4 address' : null),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
        FilledButton(onPressed: () async {
          if (!formKey.currentState!.validate()) return;
          final saved = await ref.read(cameraControllerProvider.notifier).saveProfile(nameController.text, ipController.text);
          if (saved && dialogContext.mounted) Navigator.pop(dialogContext);
        }, child: const Text('Save camera')),
      ],
    ));
    nameController.dispose();
    ipController.dispose();
  }

  Future<void> _showSettings() async {
    await showModalBottomSheet<void>(context: context, backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => SafeArea(child: Padding(padding: const EdgeInsets.all(20), child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('Preferences', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 14),
        Consumer(builder: (context, sheetRef, _) {
          final dark = sheetRef.watch(cameraControllerProvider).isDark;
          return SwitchListTile(value: dark, title: const Text('Dark appearance'), subtitle: const Text('CamPulse dashboard theme'), secondary: Icon(dark ? Icons.dark_mode_rounded : Icons.light_mode_rounded), onChanged: (_) => sheetRef.read(cameraControllerProvider.notifier).toggleTheme());
        }),
        const ListTile(leading: Icon(Icons.info_outline_rounded), title: Text('About CamPulse'), subtitle: Text('ESP32-CAM live monitor & smart controller')),
      ]))),
    );
  }

  void _toast(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}

BoxDecoration _cardDecoration(BuildContext context) => BoxDecoration(
  color: Theme.of(context).colorScheme.surface,
  borderRadius: BorderRadius.circular(20),
  border: Border.all(color: Theme.of(context).dividerColor),
);

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, required this.icon});
  final String title;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Row(children: [Icon(icon, size: 15, color: const Color(0xFF00D8E9)), const SizedBox(width: 7), Text(title, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: .9, color: Color(0xFF8390A5)))]);
}

class _MiniLabel extends StatelessWidget {
  const _MiniLabel(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Text(text, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: .8, color: Color(0xFF8390A5)));
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.icon, required this.label, required this.accent, required this.onTap});
  final IconData icon;
  final String label;
  final Color accent;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Material(color: accent.withOpacity(.09), borderRadius: BorderRadius.circular(14), child: InkWell(
    onTap: onTap, borderRadius: BorderRadius.circular(14), child: Container(
      height: 50, padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: accent.withOpacity(.2))),
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(icon, size: 17, color: accent), const SizedBox(width: 5), Flexible(child: Text(label, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: accent)))]),
    ),
  ));
}

class _ResolutionSelect extends StatelessWidget {
  const _ResolutionSelect({required this.value, required this.onChanged});
  final int value;
  final ValueChanged<int> onChanged;
  @override
  Widget build(BuildContext context) => DropdownButton<int>(
    value: [5, 8, 9, 11].contains(value) ? value : 8,
    isDense: true, underline: const SizedBox(), borderRadius: BorderRadius.circular(12),
    items: const [DropdownMenuItem(value: 5, child: Text('QVGA')), DropdownMenuItem(value: 8, child: Text('VGA')), DropdownMenuItem(value: 9, child: Text('SVGA')), DropdownMenuItem(value: 11, child: Text('HD'))],
    onChanged: (value) { if (value != null) onChanged(value); },
  );
}

class _ToggleTile extends StatelessWidget {
  const _ToggleTile({required this.title, required this.icon, required this.value, required this.onChanged});
  final String title;
  final IconData icon;
  final bool value;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) => InkWell(onTap: () => onChanged(!value), borderRadius: BorderRadius.circular(12), child: Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 10),
    decoration: BoxDecoration(color: value ? const Color(0xFF10B981).withOpacity(.09) : Colors.transparent, borderRadius: BorderRadius.circular(12), border: Border.all(color: value ? const Color(0xFF10B981).withOpacity(.25) : Theme.of(context).dividerColor)),
    child: Row(children: [Icon(icon, size: 16, color: value ? const Color(0xFF10B981) : const Color(0xFF8390A5)), const SizedBox(width: 6), Expanded(child: Text(title, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600))), Switch.adaptive(value: value, onChanged: onChanged, materialTapTargetSize: MaterialTapTargetSize.shrinkWrap)]),
  ));
}

class _AspectSelector extends StatelessWidget {
  const _AspectSelector({required this.value, required this.onChanged});
  final AspectMode value;
  final ValueChanged<AspectMode> onChanged;
  @override
  Widget build(BuildContext context) => SegmentedButton<AspectMode>(
    showSelectedIcon: false,
    segments: const [ButtonSegment(value: AspectMode.fit, label: Text('Fit')), ButtonSegment(value: AspectMode.ratio4x3, label: Text('4:3')), ButtonSegment(value: AspectMode.ratio16x9, label: Text('16:9'))],
    selected: {value}, onSelectionChanged: (values) => onChanged(values.first),
    style: const ButtonStyle(textStyle: WidgetStatePropertyAll(TextStyle(fontSize: 10, fontWeight: FontWeight.w700)), visualDensity: VisualDensity.compact),
  );
}

class _RelayButton extends StatelessWidget {
  const _RelayButton({required this.active, required this.onTap});
  final bool active;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    const _MiniLabel('AUX RELAY'), const SizedBox(height: 7),
    SizedBox(height: 41, child: FilledButton.tonalIcon(
      onPressed: onTap,
      icon: Icon(active ? Icons.lock_open_rounded : Icons.door_front_door_outlined, size: 15),
      label: Text(active ? 'Triggered' : 'Trigger door', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700)),
      style: FilledButton.styleFrom(backgroundColor: active ? const Color(0xFF10B981).withOpacity(.18) : null, foregroundColor: active ? const Color(0xFF10B981) : null, padding: const EdgeInsets.symmetric(horizontal: 10)),
    )),
  ]);
}

class _SnapshotDialog extends StatelessWidget {
  const _SnapshotDialog({required this.bytes, required this.onSave});
  final Uint8List bytes;
  final VoidCallback onSave;
  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
    child: Padding(padding: const EdgeInsets.all(16), child: Column(mainAxisSize: MainAxisSize.min, children: [
      Row(children: [const Expanded(child: Text('Snapshot preview', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800))), IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded))]),
      ClipRRect(borderRadius: BorderRadius.circular(14), child: ConstrainedBox(constraints: const BoxConstraints(maxHeight: 350), child: Image.memory(bytes, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox(height: 160, child: Center(child: Text('Could not preview image')))))),
      const SizedBox(height: 12),
      SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: onSave, icon: const Icon(Icons.download_rounded), label: const Text('Save to gallery'))),
    ])),
  );
}
