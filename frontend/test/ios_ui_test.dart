import 'dart:typed_data';

import 'package:cupertino_native_ui/cupertino_native_ui.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:chordspro/main.dart';
import 'package:chordspro/screens/song_view_screen.dart';
import 'package:chordspro/widgets/adaptive_song_card.dart';
import 'package:chordspro/widgets/lyrics_renderer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
    'ChordLyricsLine on iOS renders and handles chord tap without Material ancestor',
    (tester) async {
      String? tappedChord;

      await tester.pumpWidget(
        CupertinoApp(
          home: CupertinoPageScaffold(
            child: Center(
              child: ChordLyricsLine(
                line: '{Am}Hello {C}world',
                showChords: true,
                transposeLevel: 0,
                onChordTap: (chord) => tappedChord = chord,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.text('Am'), findsOneWidget);
      expect(find.text('C'), findsOneWidget);

      await tester.tap(find.text('Am'));
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(tappedChord, 'Am');
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'AdaptiveSongCard renders on iOS in both light and dark modes',
    (tester) async {
      var tapped = false;

      for (final brightness in [Brightness.light, Brightness.dark]) {
        tapped = false;
        await tester.pumpWidget(
          CupertinoApp(
            theme: CupertinoThemeData(brightness: brightness),
            home: CupertinoPageScaffold(
              child: Center(
                child: AdaptiveSongCard(
                  title: 'Snowman',
                  artist: 'Sia',
                  source: 'UG',
                  onTap: () => tapped = true,
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(find.text('Snowman'), findsOneWidget);
        expect(find.text('Sia'), findsOneWidget);
        expect(find.text('UG'), findsOneWidget);

        await tester.tap(find.text('Snowman'));
        await tester.pump();
        expect(tapped, isTrue);
      }
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'SongViewScreen on iOS renders in light/dark themes and opens glass chord panel',
    (tester) async {
      for (final brightness in [Brightness.light, Brightness.dark]) {
        await tester.pumpWidget(
          CupertinoApp(
            theme: CupertinoThemeData(brightness: brightness),
            builder: (context, child) => Theme(
              data: ThemeData(brightness: brightness),
              child: child ?? const SizedBox.shrink(),
            ),
            home: SongViewScreen(
              key: ValueKey(brightness),
              title: 'Test iOS Song',
              artist: 'Test Artist',
            ),
          ),
        );
        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(find.text('Test iOS Song'), findsOneWidget);
        expect(find.text('Test Artist'), findsOneWidget);
        expect(find.byType(CupertinoNativeGlassContainer), findsOneWidget);

        final collapsedGlass = tester.widget<CupertinoNativeGlassContainer>(
          find.byType(CupertinoNativeGlassContainer),
        );
        expect(collapsedGlass.shape, CupertinoGlassShape.circle);
        expect(collapsedGlass.interactive, isTrue);
        expect(collapsedGlass.onPressed, isNotNull);

        // Invoke native glass tap callback (UiKitView platform taps are native).
        collapsedGlass.onPressed!();
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Загрузка...'), findsOneWidget);
        final expandedGlass = tester.widget<CupertinoNativeGlassContainer>(
          find.byType(CupertinoNativeGlassContainer),
        );
        expect(expandedGlass.shape, CupertinoGlassShape.roundedRect);
      }
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'MusicChordsApp on iOS uses CupertinoApp and syncs Theme brightness with platform',
    (tester) async {
      if (!Hive.isBoxOpen('app_cache')) {
        await Hive.openBox<dynamic>('app_cache', bytes: Uint8List(0));
      }
      addTearDown(() async {
        if (Hive.isBoxOpen('app_cache')) {
          await Hive.box<dynamic>('app_cache').close();
        }
      });

      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

      await tester.pumpWidget(const MusicChordsApp());
      await tester.pump();

      expect(find.byType(CupertinoApp), findsOneWidget);
      expect(find.byType(MaterialApp), findsNothing);
      expect(find.byType(CupertinoNativeTabBar), findsOneWidget);

      final lightContext = tester.element(find.byType(CupertinoPageScaffold));
      expect(Theme.of(lightContext).brightness, Brightness.light);

      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      await tester.pump();

      final darkContext = tester.element(find.byType(CupertinoPageScaffold));
      expect(Theme.of(darkContext).brightness, Brightness.dark);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );
}
