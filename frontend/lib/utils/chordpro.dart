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
    final (_, chords) = _parseChordLine(chordLine);
    final result = StringBuffer();
    int last = 0;

    for (final entry in chords) {
      var position = entry.key.clamp(0, lyricLine.length);
      while (position < lyricLine.length && lyricLine[position] == ' ') {
        position++;
      }
      final safePosition = position < last ? last : position;
      if (safePosition > last) {
        result.write(lyricLine.substring(last, safePosition));
        last = safePosition;
      }
      result.write('{${entry.value}}');
    }
    result.write(lyricLine.substring(last));
    return result.toString();
  }

  static (String, List<MapEntry<int, String>>) _parseChordLine(
    String chordLine,
  ) {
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
    return (display.toString(), chords);
  }

  static bool _fits(String chordLine, String lyricLine) {
    final (_, chords) = _parseChordLine(chordLine);
    if (chords.isEmpty) return false;
    final maxPosition = chords
        .map((entry) => entry.key)
        .reduce((a, b) => a > b ? a : b);
    return maxPosition <= lyricLine.length;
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
            !isChordOnly(next.original) &&
            _fits(line.original, next.original)) {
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
