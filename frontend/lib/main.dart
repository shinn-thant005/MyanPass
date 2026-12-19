import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'screens/workstation_screen.dart';
import 'services/myanpass_api_client.dart';
import 'state/workstation_controller.dart';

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

  @override
  Widget build(BuildContext context) {
    final baseScheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF0F4C5C),
      brightness: Brightness.light,
    );

    return ChangeNotifierProvider(
      create: (_) => WorkstationController(MyanPassApiClient())..initialize(),
      child: MaterialApp(
        title: 'MyanPass — Household Linkage & Family Tree Verification',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: baseScheme,
          scaffoldBackgroundColor: const Color(0xFFF8FAFC),
          textTheme: ThemeData.light().textTheme.apply(
                fontFamilyFallback: _myanmarFontFallback,
              ),
        ),
        home: const WorkstationScreen(),
      ),
    );
  }
}
