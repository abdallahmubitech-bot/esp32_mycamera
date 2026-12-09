import 'package:flutter/material.dart';

import '../models/camera_state.dart';

class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.status, this.latency});
  final ConnectionStatus status;
  final int? latency;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      ConnectionStatus.connected => const Color(0xFF10B981),
      ConnectionStatus.connecting => const Color(0xFFFFB547),
      ConnectionStatus.offline => const Color(0xFFFF647C),
    };
    final label = switch (status) {
      ConnectionStatus.connected => 'CONNECTED',
      ConnectionStatus.connecting => 'CONNECTING',
      ConnectionStatus.offline => 'OFFLINE',
    };
    return Tooltip(
      message: status == ConnectionStatus.connected && latency != null ? 'Camera connected · $latency ms response' : label,
      child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: color.withOpacity(.12),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: color.withOpacity(.27)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (status == ConnectionStatus.connecting)
          SizedBox(width: 8, height: 8, child: CircularProgressIndicator(strokeWidth: 1.5, color: color))
        else
          Container(width: 7, height: 7, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 7),
        Text(label, style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: .7)),
      ]),
      ),
    );
  }
}
