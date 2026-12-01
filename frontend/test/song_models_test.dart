import 'package:flutter_test/flutter_test.dart';

import 'package:chordspro/models/song_models.dart';

void main() {
  test('parses explicit backend line types', () {
    final tab = SongLine.fromJson({
      'original': 'e|--0--',
      'type': 'tab',
    });
    final strum = SongLine.fromJson({
      'original': 'Strumming pattern: D DU',
      'type': 'strumming',
    });
    final lyrics = SongLine.fromJson({
      'original': 'Hello world',
      'type': 'lyrics',
    });

    expect(tab.isTab, isTrue);
    expect(strum.isStrumming, isTrue);
    expect(lyrics.isTab, isFalse);
    expect(lyrics.isStrumming, isFalse);
  });

  test('detects tab and strumming lines from old cache', () {
    final tab = SongLine.fromJson({'original': 'e|--0--3--'});
    final tabBlock = SongLine.fromJson({'original': '|--0--3--|'});
    final strum = SongLine.fromJson({
      'original': 'Strumming pattern: D DU UDU',
    });
    final lyrics = SongLine.fromJson({'original': 'Hello world'});
    final falsePositive = SongLine.fromJson({
      'original': 'Идёт последний бой',
    });
    final suggested = SongLine.fromJson({
      'original': 'Suggested Strumming: DU,DU,DU,DU',
    });

    expect(tab.isTab, isTrue);
    expect(tabBlock.isTab, isTrue);
    expect(strum.isStrumming, isTrue);
    expect(lyrics.isTab, isFalse);
    expect(lyrics.isStrumming, isFalse);
    expect(falsePositive.isStrumming, isFalse);
    expect(suggested.isStrumming, isTrue);
  });
}
