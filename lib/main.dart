import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import 'providers/camera_provider.dart';
import 'screens/dashboard_screen.dart';

void main() => runApp(const ProviderScope(child: CamPulseApp()));

class CamPulseApp extends ConsumerWidget {
  const CamPulseApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dark = ref.watch(cameraControllerProvider.select((state) => state.isDark));
    const cyan = Color(0xFF00D8E9);
    const emerald = Color(0xFF10B981);
    final base = ThemeData(useMaterial3: true, brightness: dark ? Brightness.dark : Brightness.light);
    return MaterialApp(
      title: 'CamPulse',
      debugShowCheckedModeBanner: false,
      theme: base.copyWith(
        scaffoldBackgroundColor: dark ? const Color(0xFF0B0F19) : const Color(0xFFF3F6FA),
        colorScheme: base.colorScheme.copyWith(
          primary: dark ? cyan : const Color(0xFF007F8B),
          secondary: emerald,
          surface: dark ? const Color(0xFF131A2A) : Colors.white,
          error: const Color(0xFFFF647C),
        ),
        textTheme: GoogleFonts.interTextTheme(base.textTheme).apply(
          bodyColor: dark ? const Color(0xFFE8EDF5) : const Color(0xFF152033),
          displayColor: dark ? Colors.white : const Color(0xFF152033),
        ),
        cardTheme: CardThemeData(
          color: dark ? const Color(0xFF131A2A) : Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          margin: EdgeInsets.zero,
        ),
        snackBarTheme: SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          backgroundColor: dark ? const Color(0xFF202A3B) : const Color(0xFF152033),
          contentTextStyle: const TextStyle(color: Colors.white),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        dividerColor: dark ? Colors.white.withOpacity(.08) : const Color(0xFFE6EBF1),
      ),
      home: const DashboardScreen(),
    );
  }
}
