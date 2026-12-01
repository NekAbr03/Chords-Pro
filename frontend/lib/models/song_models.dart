class SongLine {
  final String original;
  final String romaji;
  final bool isTab;
  final bool isStrumming;

  SongLine({
    required this.original,
    required this.romaji,
    this.isTab = false,
    this.isStrumming = false,
  });

  factory SongLine.fromJson(Map<String, dynamic> json) {
    final String original = (json['original'] ?? '').toString();
    final bool hasType = json.containsKey('type');
    final String type = (json['type'] ?? 'lyrics').toString();

    return SongLine(
      original: original,
      romaji: (json['romaji'] ?? '').toString(),
      isTab: type == 'tab' || (!hasType && _looksLikeTab(original)),
      isStrumming:
          type == 'strumming' || (!hasType && _looksLikeStrumming(original)),
    );
  }

  /// Fallback for cached/old backend responses that did not mark tab blocks.
  static bool _looksLikeTab(String text) {
    final String line = text.trim();
    if (line.isEmpty) return false;
    if (RegExp(r'^[eEADGBeadgb]\s*\|').hasMatch(line)) return true;
    if (RegExp(r'\|[-0-9hp/\\xX~ ]{4,}\|').hasMatch(line)) return true;
    return false;
  }

  static bool _looksLikeStrumming(String text) {
    final String lower = text.trim().toLowerCase();
    return RegExp(
      r'^(suggested\s+)?(strumm?ing(\s+pattern)?|бой|схема\s+боя)(\s*:|\s*$)',
    ).hasMatch(lower);
  }
}

class ChordData {
  final String name;
  final String positions;

  ChordData(this.name, this.positions);
}
