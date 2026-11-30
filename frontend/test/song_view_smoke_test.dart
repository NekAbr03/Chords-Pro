import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:chordspro/screens/song_view_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('SongViewScreen renders without layout exceptions', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: SongViewScreen(title: 'Test song', artist: 'Test artist'),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('Test song'), findsOneWidget);
  });

  testWidgets('Android chord panel opens and closes', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: SongViewScreen(title: 'Test song', artist: 'Test artist'),
      ),
    );
    await tester.pump();

    expect(find.byIcon(Icons.music_note), findsOneWidget);

    await tester.tap(find.byIcon(Icons.music_note));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Загрузка...'), findsOneWidget);
    expect(find.byIcon(Icons.music_note), findsNothing);
  });
}
