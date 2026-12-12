import 'package:flutter/material.dart';

import 'screens/role_entry_screen.dart';
import 'service/queuedrop_api_service.dart';

const Color kQueueDropBlue = Color(0xFF1E4DB7);

final ColorScheme kLightColorScheme = ColorScheme.fromSeed(
  seedColor: kQueueDropBlue,
  brightness: Brightness.light,
).copyWith(
  primary: kQueueDropBlue,
  onPrimary: Colors.white,
  surface: Colors.white,
);

final ColorScheme kDarkColorScheme = ColorScheme.fromSeed(
  seedColor: kQueueDropBlue,
  brightness: Brightness.dark,
);

void main() {
  runApp(const QueueDropApp());
}

class QueueDropApp extends StatefulWidget {
  const QueueDropApp({super.key, this.apiService});

  final QueueDropApiService? apiService;

  @override
  State<QueueDropApp> createState() => _QueueDropAppState();
}

class _QueueDropAppState extends State<QueueDropApp> {
  ThemeMode _themeMode = ThemeMode.light;

  void _toggleTheme() {
    setState(() {
      _themeMode =
          _themeMode == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
    });
  }

  ThemeData _buildTheme(ColorScheme scheme) {
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          shape: shape,
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 48),
          shape: shape,
          side: BorderSide(color: scheme.primary),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        indicatorColor: scheme.primaryContainer,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'QueueDrop',
      theme: _buildTheme(kLightColorScheme),
      darkTheme: _buildTheme(kDarkColorScheme),
      themeMode: _themeMode,
      home: RoleEntryScreen(
        onToggleTheme: _toggleTheme,
        isDarkMode: _themeMode == ThemeMode.dark,
        apiService: widget.apiService,
      ),
    );
  }
}
// commit