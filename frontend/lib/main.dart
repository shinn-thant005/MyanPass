import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'screens/app_shell_screen.dart';
import 'services/myanpass_api_client.dart';
import 'services/scan_service.dart';
import 'state/workstation_controller.dart';
import 'theme/myanpass_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyanPassApp());
}

class MyanPassApp extends StatelessWidget {
  const MyanPassApp({super.key});

  static const List<String> _myanmarFontFallback = [
    'Noto Sans Myanmar',
    'Myanmar Text',
    'Padauk',
    'Pyidaungsu',
    'Myanmar Sangam MN',
    'sans-serif',
  ];

  ThemeData _buildLightTheme() {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF0F4C5C),
      brightness: Brightness.light,
      surface: Colors.white,
    ).copyWith(
      surfaceContainerHigh: Colors.white,
      surfaceContainerHighest: const Color(0xFFF1F5F9),
    );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme,
      scaffoldBackgroundColor: MyanPassPalette.light.canvasBg,
      dividerColor: MyanPassPalette.light.borderSubtle,
      textTheme: ThemeData.light().textTheme.apply(
            fontFamilyFallback: _myanmarFontFallback,
          ),
      popupMenuTheme: PopupMenuThemeData(
        color: MyanPassPalette.light.surface,
        surfaceTintColor: Colors.transparent,
      ),
      extensions: const [MyanPassPalette.light],
    );
  }

  ThemeData _buildDarkTheme() {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF7CB4F8),
      brightness: Brightness.dark,
      surface: MyanPassPalette.dark.surface,
    ).copyWith(
      primary: const Color(0xFF7CB4F8),
      onPrimary: const Color(0xFF0F172A),
      secondary: const Color(0xFF2DD4BF),
      onSecondary: const Color(0xFF0F172A),
      outlineVariant: MyanPassPalette.dark.border,
      surfaceContainerHigh: MyanPassPalette.dark.surface,
      surfaceContainerHighest: MyanPassPalette.dark.surfaceSubtle,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: MyanPassPalette.dark.canvasBg,
      canvasColor: MyanPassPalette.dark.surface,
      cardColor: MyanPassPalette.dark.surface,
      dividerColor: MyanPassPalette.dark.border,
      textTheme: ThemeData.dark().textTheme.apply(
            fontFamilyFallback: _myanmarFontFallback,
            bodyColor: MyanPassPalette.dark.textPrimary,
            displayColor: MyanPassPalette.dark.textPrimary,
          ),
      inputDecorationTheme: InputDecorationTheme(
        fillColor: MyanPassPalette.dark.surfaceMuted,
        labelStyle: TextStyle(color: MyanPassPalette.dark.textMuted),
        hintStyle: TextStyle(color: MyanPassPalette.dark.textMuted),
        enabledBorder: OutlineInputBorder(
          borderSide: BorderSide(color: MyanPassPalette.dark.border),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: MyanPassPalette.dark.surface,
        surfaceTintColor: Colors.transparent,
      ),
      extensions: const [MyanPassPalette.dark],
    );
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => WorkstationController(MyanPassApiClient())..initialize(),
        ),
        // TODO: Swap MockScanService for HttpScanService when local vision FastAPI is ready.
        Provider<ScanService>(
          create: (_) => const MockScanService(),
        ),
      ],
      child: Consumer<WorkstationController>(
        builder: (context, controller, _) => MaterialApp(
          title: 'MyanPass — Household Linkage & Family Tree Verification',
          debugShowCheckedModeBanner: false,
          themeMode: controller.themeMode,
          theme: _buildLightTheme(),
          darkTheme: _buildDarkTheme(),
          home: const AppShellScreen(),
        ),
      ),
    );
  }
}
