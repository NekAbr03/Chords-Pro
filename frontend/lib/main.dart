import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:google_fonts/google_fonts.dart';

import 'screens/main_screen.dart';
import 'services/cache_service.dart'; // Импорт нового сервиса

/// Predictive back with a stronger scale than Flutter's default 0.90.
class StrongPredictiveBackPageTransitionsBuilder extends PageTransitionsBuilder {
  const StrongPredictiveBackPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final Widget predictive = const PredictiveBackPageTransitionsBuilder()
        .buildTransitions(
          route,
          context,
          animation,
          secondaryAnimation,
          child,
        );

    return AnimatedScale(
      scale: route.popGestureInProgress ? 0.84 : 1.0,
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOutCubic,
      alignment: Alignment.center,
      child: predictive,
    );
  }
}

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

    final bool useGlassBackground = kIsWeb || (!kIsWeb && Platform.isIOS);
    final lightBg = useGlassBackground
        ? const Color(0xFFF2F2F7)
        : const Color(0xFFFDFDFD);
    final darkBg = useGlassBackground
        ? const Color(0xFF000000)
        : const Color(0xFF150E20);

    return DynamicColorBuilder(
      builder: (lightDynamic, darkDynamic) {
        if (!kIsWeb && Platform.isIOS) {
          // iOS Entry Point -> Liquid Glass
          return const CupertinoApp(
            title: 'Chords Pro',
            debugShowCheckedModeBanner: false,
            theme: CupertinoThemeData(
              brightness: Brightness.dark, // Glass UI looks best in dark
              primaryColor: Color(0xFFD0BCFF),
              scaffoldBackgroundColor: Colors.black,
            ),
            home: MainScreen(),
          );
        }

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
                TargetPlatform.android: StrongPredictiveBackPageTransitionsBuilder(),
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
                TargetPlatform.android: StrongPredictiveBackPageTransitionsBuilder(),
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
