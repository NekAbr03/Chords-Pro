class MusicTheory {
  static const _notes = [
    'C',
    'C#',
    'D',
    'D#',
    'E',
    'F',
    'F#',
    'G',
    'G#',
    'A',
    'A#',
    'B',
  ];

  static const _flatToSharp = {
    'Db': 'C#',
    'Eb': 'D#',
    'Gb': 'F#',
    'Ab': 'G#',
    'Bb': 'A#',
    'Cb': 'B',
    'Fb': 'E',
  };

  // Common open/barre shapes. Unknown chords return null and are shown by name.
  static const Map<String, String> _chordShapes = {
    'C': 'x32010',
    'Csus2': 'x30033',
    'Csus4': 'x33011',
    'Cm': 'x35543',
    'C7': 'x32310',
    'Cmaj7': 'x32000',
    'Cm7': 'x35343',
    'C#': 'x46664',
    'C#m': 'x46654',
    'C#7': 'x46464',
    'C#m7': 'x46454',
    'D': 'xx0232',
    'Dsus2': 'xx0230',
    'Dsus4': 'xx0233',
    'Dm': 'xx0231',
    'D7': 'xx0212',
    'Dmaj7': 'xx0222',
    'Dm7': 'xx0211',
    'D#': 'x68886',
    'D#m': 'x68876',
    'D#7': 'x68686',
    'E': '022100',
    'Esus2': '024x00',
    'Em': '022000',
    'E7': '020100',
    'Emaj7': '021100',
    'Em7': '022030',
    'Esus4': '022200',
    'F': '133211',
    'Fsus2': '133011',
    'Fsus4': '133311',
    'Fm': '133111',
    'F7': '131211',
    'Fmaj7': 'x33210',
    'Fm7': '131111',
    'F#': '244322',
    'F#m': '244222',
    'F#7': '242322',
    'F#m7': '242222',
    'G': '320003',
    'Gsus2': '300033',
    'Gsus4': '320013',
    'Gm': '355333',
    'G7': '320001',
    'Gmaj7': '320002',
    'Gm7': '353333',
    'G#': '466544',
    'G#m': '466444',
    'G#7': '464544',
    'A': 'x02220',
    'Asus2': 'x02200',
    'Asus4': 'x02230',
    'Am': 'x02210',
    'A7': 'x02020',
    'Amaj7': 'x02120',
    'Am7': 'x02010',
    'A#': 'x13331',
    'A#m': 'x13321',
    'A#7': 'x13131',
    'A#maj7': 'x13231',
    'A#m7': 'x13121',
    'B': 'x24442',
    'Bsus2': 'x24422',
    'Bsus4': 'x24452',
    'Bm': 'x24432',
    'B7': 'x21202',
    'Bmaj7': 'x24342',
    'Bm7': 'x24232',
  };

  static String? positionsFor(String chord) {
    final String trimmed = chord.trim();
    if (trimmed.isEmpty) return null;

    // Bass note in slash chords does not change the shape we display.
    final String base = trimmed.split('/').first;
    final match = RegExp(r'^([A-G][#b]?)(.*)$').firstMatch(base);
    if (match == null) return null;

    final String root = _flatToSharp[match.group(1)!] ?? match.group(1)!;
    String suffix = match.group(2)!;
    if (suffix == 'min') suffix = 'm';
    if (suffix == 'maj') suffix = '';
    return _chordShapes['$root$suffix'];
  }

  static String transposeChord(String chord, int semitones) {
    if (semitones == 0) return chord;
    if (chord.contains('/')) {
      return chord
          .split('/')
          .map((part) => transposeChord(part, semitones))
          .join('/');
    }
    final match = RegExp(r'^([A-G][#b]?)(.*)$').firstMatch(chord);
    if (match == null) return chord;
    String root = match.group(1)!;
    String suffix = match.group(2)!;
    String lookupRoot = _flatToSharp[root] ?? root;
    int index = _notes.indexOf(lookupRoot);
    if (index == -1) return chord;
    int newIndex = (index + semitones) % 12;
    if (newIndex < 0) newIndex += 12;
    return _notes[newIndex] + suffix;
  }
}
