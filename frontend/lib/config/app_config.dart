import 'dart:async';
import 'package:flutter/foundation.dart'; // Для debugPrint
import 'package:http/http.dart' as http;

class _PermanentHttpException implements Exception {
  const _PermanentHttpException(this.statusCode, this.url);

  final int statusCode;
  final String url;

  @override
  String toString() => 'HTTP $statusCode для $url';
}

class AppConfig {
  // Продакшн-URL бэкенда. Переопределяется при сборке:
  // flutter build apk --dart-define=API_BASE=https://example.com
  static const String baseUrl = String.fromEnvironment(
    'API_BASE',
    defaultValue: 'https://chords.nekabr.top',
  );

  /// Выполняет GET запрос с автоматическими повторными попытками
  /// 1-я попытка: сразу
  /// 2-я попытка: через 1 секунду
  /// 3-я попытка: через 2 секунды
  /// Если все попытки провалены, пробрасывает исключение
  static Future<http.Response> getWithRetry(
    String url, {
    int maxAttempts = 3,
  }) async {
    final List<int> delaySeconds = [0, 1, 2];

    for (int attempt = 1; attempt <= maxAttempts; attempt++) {
      try {
        // Ожидаем перед попыткой (для 2-й и 3-й попыток)
        if (attempt > 1) {
          await Future.delayed(Duration(seconds: delaySeconds[attempt - 1]));
        }

        final Uri uri = Uri.parse(url);
        final response = await http
            .get(uri)
            .timeout(
              const Duration(seconds: 30),
              onTimeout: () =>
                  throw TimeoutException('Timeout при получении $url'),
            );

        // Если статус 200 - успех
        if (response.statusCode == 200) {
          return response;
        }

        // 4xx (кроме таймаута и rate limit) повторять бессмысленно.
        if (response.statusCode >= 400 &&
            response.statusCode < 500 &&
            response.statusCode != 408 &&
            response.statusCode != 429) {
          throw _PermanentHttpException(response.statusCode, url);
        }

        // Если статус не 200, выводим ошибку и продолжаем попытки
        debugPrint(
          'getWithRetry попытка $attempt/$maxAttempts: статус ${response.statusCode} для $url',
        );
      } on _PermanentHttpException {
        rethrow;
      } catch (e) {
        // Выводим ошибку при исключении
        debugPrint(
          'getWithRetry попытка $attempt/$maxAttempts: исключение для $url - $e',
        );

        // Если это последняя попытка, пробрасываем исключение
        if (attempt == maxAttempts) {
          rethrow;
        }
      }
    }

    // Этот код не должен быть достигнут, но на случай
    throw Exception(
      'getWithRetry: все $maxAttempts попытки провалены для $url',
    );
  }
}
