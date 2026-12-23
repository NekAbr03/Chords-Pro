import 'package:flutter/foundation.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:google_fonts/google_fonts.dart';

import 'screens/main_screen.dart';
import 'services/cache_service.dart'; // Импорт нового сервиса
import 'utils/platform_utils.dart';

// ВАЖНО: main теперь асинхронный (Future<void>)
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Инициализация локальной БД
  await CacheService.initHive();

  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      systemNavigationBarColor: Colors.transparent,
      statusBarColor: Colors.transparent,
    ),
  );

  runApp(const MusicChordsApp());
}

class MusicChordsApp extends StatelessWidget {
  const MusicChordsApp({super.key});

  @override
  Widget build(BuildContext context) {
    const pastelPurple = Color(0xFFD0BCFF);

    if (isCupertinoPlatform) {
      // iOS Entry Point -> Native Cupertino + Liquid Glass (light & dark)
      return CupertinoApp(
        title: 'Chords Pro',
        debugShowCheckedModeBanner: false,
        theme: const CupertinoThemeData(
          primaryColor: pastelPurple,
          scaffoldBackgroundColor: CupertinoColors.systemBackground,
        ),
        builder: (context, child) {
          // Keep Material Theme brightness in sync with system appearance so
          // cupertino_native_ui native views resolve light/dark accurately.
          final brightness = MediaQuery.platformBrightnessOf(context);
          return Theme(
            data: ThemeData(
              useMaterial3: true,
              brightness: brightness,
              colorScheme: ColorScheme.fromSeed(
                seedColor: pastelPurple,
                brightness: brightness,
              ),
            ),
            child: child ?? const SizedBox.shrink(),
          );
        },
        home: const MainScreen(),
      );
    }

    final lightBg = kIsWeb
        ? const Color(0xFFF2F2F7)
        : const Color(0xFFFDFDFD);
    final darkBg = kIsWeb
        ? const Color(0xFF000000)
        : const Color(0xFF150E20);

    return DynamicColorBuilder(
      builder: (lightDynamic, darkDynamic) {
        // Android / Web Entry Point -> Material 3
        ColorScheme lightScheme =
            lightDynamic?.copyWith(brightness: Brightness.light) ??
            ColorScheme.fromSeed(
              seedColor: pastelPurple,
              brightness: Brightness.light,
            );
        ColorScheme darkScheme =
            darkDynamic?.copyWith(brightness: Brightness.dark) ??
            ColorScheme.fromSeed(
              seedColor: pastelPurple,
              brightness: Brightness.dark,
            );

        return MaterialApp(
          title: 'Chords Pro',
          debugShowCheckedModeBanner: false,
          themeMode: ThemeMode.system,
          theme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.light,
            colorScheme: lightScheme,
            scaffoldBackgroundColor: lightBg,
            textTheme: GoogleFonts.robotoTextTheme(ThemeData.light().textTheme),
            pageTransitionsTheme: const PageTransitionsTheme(
              builders: {
                TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
                TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
              },
            ),
          ),
          darkTheme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.dark,
            colorScheme: darkScheme,
            scaffoldBackgroundColor: darkBg,
            textTheme: GoogleFonts.robotoTextTheme(ThemeData.dark().textTheme),
            pageTransitionsTheme: const PageTransitionsTheme(
              builders: {
                TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
                TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
              },
            ),
          ),
          home: const MainScreen(),
        );
      },
    );
  }
}
