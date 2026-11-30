import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class FavoritesService {
  static const String _key = 'favorites_songs';

  /// Decodes one stored record, ignoring malformed JSON or non-map values.
  static Map<String, dynamic>? _decode(String raw) {
    try {
      final dynamic value = jsonDecode(raw);
      if (value is Map<String, dynamic>) return value;
      if (value is Map) return Map<String, dynamic>.from(value);
    } catch (_) {
      // Corrupted entry: skip it instead of breaking the whole library.
    }
    return null;
  }

  static Future<List<Map<String, dynamic>>> getFavorites() async {
    final prefs = await SharedPreferences.getInstance();
    final List<String> rawList = prefs.getStringList(_key) ?? [];
    return rawList
        .map(_decode)
        .whereType<Map<String, dynamic>>()
        .toList();
  }

  static Future<void> toggleFavorite(Map<String, dynamic> song) async {
    final prefs = await SharedPreferences.getInstance();
    final List<String> rawList = prefs.getStringList(_key) ?? [];
    final String? targetUrl = song['url']?.toString();
    if (targetUrl == null) return;

    final int existingIndex = rawList.indexWhere((raw) {
      return _decode(raw)?['url']?.toString() == targetUrl;
    });
    if (existingIndex != -1) {
      rawList.removeAt(existingIndex);
    } else {
      rawList.add(jsonEncode(song));
    }
    await prefs.setStringList(_key, rawList);
  }

  static Future<bool> isFavorite(String url) async {
    final prefs = await SharedPreferences.getInstance();
    final List<String> rawList = prefs.getStringList(_key) ?? [];
    return rawList.any((raw) => _decode(raw)?['url']?.toString() == url);
  }
}
