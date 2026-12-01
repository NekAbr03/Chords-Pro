import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chordspro/widgets/lyrics_renderer.dart';

void main() {
  testWidgets('chords sit above the lyric segment they precede', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 320,
              child: ChordLyricsLine(
                line: '{D}Hello {A}world',
                showChords: true,
                onChordTap: (_) {},
              ),
            ),
          ),
        ),
      ),
    );

    final dChord = tester.getTopLeft(find.text('D'));
    final hello = tester.getTopLeft(find.textContaining('Hello'));
    final aChord = tester.getTopLeft(find.text('A'));
    final world = tester.getTopLeft(find.textContaining('world'));

    expect(dChord.dx, closeTo(hello.dx, 1));
    expect(dChord.dy, lessThan(hello.dy));
    expect(aChord.dx, greaterThan(dChord.dx));
    expect(aChord.dx, closeTo(world.dx, 1));
    expect(aChord.dy, lessThan(world.dy));
  });
}
