import 'package:flutter_test/flutter_test.dart';

import 'package:chordspro/utils/music_theory.dart';

void main() {
  group('MusicTheory.transposeChord', () {
    test('transposes naturals', () {
      expect(MusicTheory.transposeChord('C', 2), 'D');
      expect(MusicTheory.transposeChord('G', 5), 'C');
    });

    test('handles minor and seventh suffixes', () {
      expect(MusicTheory.transposeChord('Am', 3), 'Cm');
      expect(MusicTheory.transposeChord('C#m7', -1), 'Cm7');
    });

    test('normalizes flats', () {
      expect(MusicTheory.transposeChord('Bb', 1), 'B');
    });

    test('transposes slash chords on both sides', () {
      expect(MusicTheory.transposeChord('D/F#', 2), 'E/G#');
    });

    test('keeps unknown tokens untouched', () {
      expect(MusicTheory.transposeChord('N.C.', 2), 'N.C.');
    });
  });

  group('MusicTheory.positionsFor', () {
    test('returns known open shapes', () {
      expect(MusicTheory.positionsFor('C'), 'x32010');
      expect(MusicTheory.positionsFor('Em'), '022000');
    });

    test('returns barre shapes for sharp chords', () {
      expect(MusicTheory.positionsFor('C#m'), 'x46654');
    });

    test('renders suspended chords', () {
      expect(MusicTheory.positionsFor('Bsus2'), 'x24422');
      expect(MusicTheory.positionsFor('Asus4'), 'x02230');
      expect(MusicTheory.positionsFor('Dsus2'), 'xx0230');
    });

    test('uses the root shape for slash chords', () {
      expect(MusicTheory.positionsFor('D/F#'), 'xx0232');
    });

    test('returns null for unknown chords', () {
      expect(MusicTheory.positionsFor('H7'), isNull);
      expect(MusicTheory.positionsFor('Cadd9'), isNull);
    });
  });
}
