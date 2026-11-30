import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chordspro/models/song_models.dart';
import 'package:chordspro/utils/music_theory.dart';
import 'package:chordspro/widgets/guitar_chord_widget.dart';

void main() {
  testWidgets('GuitarChordWidget paints a suspended chord', (tester) async {
    final positions = MusicTheory.positionsFor('Bsus2');
    expect(positions, isNotNull);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: GuitarChordWidget(
              chord: ChordData('Bsus2', positions!),
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('Bsus2'), findsOneWidget);
  });
}
