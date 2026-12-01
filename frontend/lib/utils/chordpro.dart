import '../models/song_models.dart';

/// Helpers for data that comes from old backend responses/caches where chords
/// and lyrics are separate lines (UG-style chord line above the lyric line).
class ChordPro {
  static final RegExp _chordMarker = RegExp(r'\{([^{}]+)\}');

  static bool isChordOnly(String line) {
    if (!_chordMarker.hasMatch(line)) return false;
    return line.replaceAll(_chordMarker, '').trim().isEmpty;
  }

  static String merge(String chordLine, String lyricLine) {
    final display = StringBuffer();
    final chords = <MapEntry<int, String>>[];
    int last = 0;

    for (final match in _chordMarker.allMatches(chordLine)) {
      display.write(chordLine.substring(last, match.start));
      final chord = match.group(1)!;
      chords.add(MapEntry(display.length, chord));
      display.write(chord);
      last = match.end;
    }
    display.write(chordLine.substring(last));

    String result = lyricLine;
    for (final entry in chords.reversed) {
      final position = entry.key.clamp(0, result.length);
      result =
          '${result.substring(0, position)}{${entry.value}}'
          '${result.substring(position)}';
    }
    return result;
  }

  /// Merges consecutive "chord line + lyric line" pairs.
  static List<SongLine> mergeLegacyLines(List<SongLine> lines) {
    final result = <SongLine>[];
    int index = 0;

    while (index < lines.length) {
      final line = lines[index];
      if (isChordOnly(line.original) && index + 1 < lines.length) {
        final next = lines[index + 1];
        if (!next.isTab &&
            !next.isStrumming &&
            next.original.trim().isNotEmpty &&
            !next.original.trimLeft().startsWith('[') &&
            !isChordOnly(next.original)) {
          result.add(
            SongLine(
              original: merge(line.original, next.original),
              romaji: next.romaji,
              isStrumming: next.isStrumming,
            ),
          );
          index += 2;
          continue;
        }
      }

      result.add(line);
      index++;
    }

    return result;
  }
}
