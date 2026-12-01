import 'package:flutter_test/flutter_test.dart';

import 'package:chordspro/models/song_models.dart';
import 'package:chordspro/utils/chordpro.dart';

void main() {
  test('detects chord-only lines', () {
    expect(ChordPro.isChordOnly('{Em}   {G}'), isTrue);
    expect(ChordPro.isChordOnly('        {Bm}'), isTrue);
    expect(ChordPro.isChordOnly('{Em}Today'), isFalse);
    expect(ChordPro.isChordOnly('plain text'), isFalse);
  });

  test('merges a chord line with the lyric below', () {
    expect(
      ChordPro.merge('{Em}   {G}   {D}', 'Today is gonna be the day'),
      '{Em}Today {G}is {D}gonna be the day',
    );
  });

  test('ignores brace width when computing columns', () {
    expect(
      ChordPro.merge('        {Bm}', 'But the very next day'),
      'But the {Bm}very next day',
    );
  });

  test('does not nest markers when chords are past the lyric end', () {
    expect(ChordPro.merge('{Cm} {Fm}', '.'), '{Cm}.{Fm}');
  });

  test('merges legacy line pairs but keeps tabs untouched', () {
    final lines = [
      SongLine(original: '{Em}   {G}', romaji: ''),
      SongLine(original: 'Today is gonna be the day', romaji: ''),
      SongLine(original: 'e|--0--|', romaji: '', isTab: true),
      SongLine(original: '{C}', romaji: ''),
      SongLine(original: 'Hello world', romaji: ''),
    ];

    final merged = ChordPro.mergeLegacyLines(lines);
    expect(merged.length, 3);
    expect(merged[0].original, '{Em}Today {G}is gonna be the day');
    expect(merged[1].isTab, isTrue);
    expect(merged[2].original, '{C}Hello world');
  });

  test('does not merge a chord line into a section header', () {
    final lines = [
      SongLine(original: '{Em}', romaji: ''),
      SongLine(original: '[Verse]', romaji: ''),
      SongLine(original: 'Some lyrics', romaji: ''),
    ];
    final merged = ChordPro.mergeLegacyLines(lines);
    expect(merged.length, 3);
    expect(merged[0].original, '{Em}');
    expect(merged[1].original, '[Verse]');
    expect(merged[2].original, 'Some lyrics');
  });

  test('does not merge chords into a punctuation-only lyric', () {
    final lines = [
      SongLine(original: '{Cm} {Fm}', romaji: ''),
      SongLine(original: '.', romaji: ''),
    ];
    final merged = ChordPro.mergeLegacyLines(lines);
    expect(merged.length, 2);
    expect(merged[0].original, '{Cm} {Fm}');
    expect(merged[1].original, '.');
  });
}
