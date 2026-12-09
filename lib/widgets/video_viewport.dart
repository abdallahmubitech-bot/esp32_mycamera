import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_mjpeg/flutter_mjpeg.dart';

import '../models/camera_state.dart';

class VideoViewport extends StatelessWidget {
  const VideoViewport({super.key, required this.ip, required this.connected, required this.frameSize, required this.aspectMode, required this.onFullscreen, required this.onRetry, required this.retryKey});

  final String ip;
  final bool connected;
  final int frameSize;
  final AspectMode aspectMode;
  final VoidCallback onFullscreen;
  final VoidCallback onRetry;
  final int retryKey;

  String get resolution => switch (frameSize) { 5 => 'QVGA', 8 => 'VGA', 9 => 'SVGA', 11 => 'HD', _ => 'CUSTOM' };

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ratio = switch (aspectMode) { AspectMode.ratio4x3 => 4 / 3, AspectMode.ratio16x9 => 16 / 9, AspectMode.fit => null };
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF050912),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFF00D8E9).withOpacity(dark ? .22 : .35)),
        boxShadow: [BoxShadow(color: const Color(0xFF00D8E9).withOpacity(.08), blurRadius: 28, spreadRadius: 1)],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(fit: StackFit.expand, children: [
        if (ip.isNotEmpty && connected)
          Center(child: ratio == null ? SizedBox.expand(child: _stream(ip)) : AspectRatio(aspectRatio: ratio, child: _stream(ip)))
        else
          _NoCamera(connected: connected, hasIp: ip.isNotEmpty),
        Positioned(left: 14, top: 14, child: _Badge(child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 6, height: 6, decoration: const BoxDecoration(color: Color(0xFFFF5269), shape: BoxShape.circle)),
          const SizedBox(width: 6),
          const Text('LIVE', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1)),
        ]))),
        Positioned(right: 14, top: 14, child: _Badge(child: Text(resolution, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: .7)))),
        Positioned(right: 12, bottom: 12, child: IconButton.filledTonal(
          tooltip: 'Fullscreen', onPressed: onFullscreen,
          style: IconButton.styleFrom(backgroundColor: Colors.black.withOpacity(.54), foregroundColor: Colors.white),
          icon: const Icon(Icons.fullscreen_rounded),
        )),
        if (!connected && ip.isNotEmpty)
          Positioned(left: 14, bottom: 20, child: Text('Waiting for camera connection', style: TextStyle(color: Colors.white.withOpacity(.65), fontSize: 11))),
      ]),
    );
  }

  Widget _stream(String ip) => InteractiveViewer(
        minScale: 1,
        maxScale: 4,
        child: _AutoRetryMjpeg(
          key: ValueKey('$ip:$frameSize:$retryKey'),
          stream: Uri(scheme: 'http', host: ip, port: 81, path: '/stream').toString(),
          onManualRetry: onRetry,
        ),
      );
}

class _AutoRetryMjpeg extends StatefulWidget {
  const _AutoRetryMjpeg({super.key, required this.stream, required this.onManualRetry});
  final String stream;
  final VoidCallback onManualRetry;

  @override
  State<_AutoRetryMjpeg> createState() => _AutoRetryMjpegState();
}

class _AutoRetryMjpegState extends State<_AutoRetryMjpeg> {
  int _attempt = 0;
  bool _retryScheduled = false;
  Timer? _retryTimer;

  void _scheduleRetry() {
    if (_retryScheduled) return;
    _retryScheduled = true;
    _retryTimer = Timer(const Duration(seconds: 3), () {
      if (!mounted) return;
      setState(() { _retryScheduled = false; _attempt++; });
    });
  }

  void _retryNow() {
    _retryTimer?.cancel();
    setState(() { _retryScheduled = false; _attempt++; });
    widget.onManualRetry();
  }

  @override
  void dispose() { _retryTimer?.cancel(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Mjpeg(
        key: ValueKey('${widget.stream}:$_attempt'),
        isLive: true,
        stream: widget.stream,
        timeout: const Duration(seconds: 10),
        fit: BoxFit.contain,
        loading: (context) => const _LoadingStream(),
        error: (context, error, stack) {
          _scheduleRetry();
          return _StreamError(onRetry: _retryNow, retryScheduled: _retryScheduled);
        },
      );
}

class _Badge extends StatelessWidget {
  const _Badge({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(color: Colors.black.withOpacity(.62), borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white.withOpacity(.12))),
        child: DefaultTextStyle(style: const TextStyle(color: Colors.white), child: child),
      );
}

class _LoadingStream extends StatelessWidget {
  const _LoadingStream();
  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        Container(color: const Color(0xFF111827)),
        ...List.generate(5, (i) => Positioned(top: i * 43.0, left: 0, right: 0, child: Container(height: 1, color: Colors.white.withOpacity(.025)))),
        const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(width: 25, height: 25, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF00D8E9))),
          SizedBox(height: 12), Text('Connecting to camera…', style: TextStyle(color: Colors.white70, fontSize: 12)),
        ])),
      ]);
}

class _StreamError extends StatelessWidget {
  const _StreamError({required this.onRetry, required this.retryScheduled});
  final VoidCallback onRetry;
  final bool retryScheduled;
  @override
  Widget build(BuildContext context) => Container(
        color: const Color(0xFF101725),
        child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.videocam_off_outlined, size: 30, color: Colors.white54),
          const SizedBox(height: 8),
          const Text('Stream unavailable', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(retryScheduled ? 'Retrying automatically…' : 'Retrying…', style: const TextStyle(color: Colors.white54, fontSize: 11)),
          const SizedBox(height: 4),
          TextButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh_rounded, size: 16), label: const Text('Try now')),
        ])),
      );
}

class _NoCamera extends StatelessWidget {
  const _NoCamera({required this.connected, required this.hasIp});
  final bool connected;
  final bool hasIp;
  @override
  Widget build(BuildContext context) => Container(
        color: const Color(0xFF101725),
        child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 68, height: 68, decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withOpacity(.04), border: Border.all(color: Colors.white.withOpacity(.08))), child: const Icon(Icons.videocam_outlined, size: 30, color: Color(0xFF00D8E9))),
          const SizedBox(height: 14),
          Text(hasIp ? (connected ? 'Waiting for stream' : 'Camera is offline') : 'Connect your camera', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
          const SizedBox(height: 5),
          const Text('Your live feed will appear here', style: TextStyle(color: Colors.white54, fontSize: 12)),
        ])),
      );
}
