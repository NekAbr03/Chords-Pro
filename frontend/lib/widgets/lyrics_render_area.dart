import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cupertino_native/cupertino_native.dart';

import '../config/app_config.dart';
import '../models/song_models.dart';
import '../services/cache_service.dart'; // Импорт CacheService
import '../utils/chordpro.dart';
import 'lyrics_renderer.dart';

class LyricsRenderArea extends StatefulWidget {
  final String? url;
  final int transposeLevel;
  final double bottomPadding;
  final Function(int)? onTransposeChange;
  final Function(List<String>)? onChordsLoaded;
  final Function(String)? onChordTap;
  final Function(Map<String, dynamic>)? onSongData;

  const LyricsRenderArea({
    super.key,
    this.url,
    required this.transposeLevel,
    required this.bottomPadding,
    this.onTransposeChange,
    this.onChordsLoaded,
    this.onChordTap,
    this.onSongData,
  });

  @override
  State<LyricsRenderArea> createState() => _LyricsRenderAreaState();
}

class _LyricsRenderAreaState extends State<LyricsRenderArea> {
  final bool _showRomaji = false;
  final bool _showChords = true;
  List<SongLine> _parsedLines = [];
  bool _isLoading = true;
  bool _isError = false;
  bool _isSlowLoading = false;
  String? _errorMessage;
  Timer? _loadingTimer;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _loadingTimer?.cancel();
    super.dispose();
  }

  // Вспомогательный метод для обработки JSON (чтобы не дублировать код)
  void _processJsonData(Map<String, dynamic> decodedMap) {
    final dynamic rawLines = decodedMap['lines'];
    if (rawLines is! List) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isError = true;
          _isSlowLoading = false;
          _errorMessage = 'Некорректный ответ сервера';
        });
      }
      return;
    }
    final List<dynamic> linesList = rawLines;

    // Логика извлечения уникальных аккордов
    final List<String> orderedChords = [];
    final Set<String> seenChords = {};
    final RegExp chordRegex = RegExp(r'\{([^}]+)\}');

    for (var lineJson in linesList) {
      if (lineJson is! Map) continue;
      if (lineJson['type'] == 'tab') continue;
      String original = (lineJson['original'] ?? '').toString();
      final matches = chordRegex.allMatches(original);
      for (var match in matches) {
        final chord = match.group(1);
        if (chord != null && !seenChords.contains(chord)) {
          seenChords.add(chord);
          orderedChords.add(chord);
        }
      }
    }

    // Передаем аккорды наверх (в SongViewScreen)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        widget.onChordsLoaded?.call(orderedChords);
        widget.onSongData?.call(decodedMap);
      }
    });

    setState(() {
      final parsed = linesList
          .whereType<Map>()
          .map((json) => SongLine.fromJson(Map<String, dynamic>.from(json)))
          .toList();
      _parsedLines = ChordPro.mergeLegacyLines(parsed);
    });
  }

  Future<void> _loadData() async {
    if (widget.url == null) {
      setState(() {
        _isLoading = false;
        _isError = true;
        _errorMessage = 'Песня не найдена';
      });
      return;
    }

    // 1. Проверяем кэш
    final cachedData = CacheService.getSongData(widget.url!);
    if (cachedData != null) {
      // Если есть в кэше, показываем сразу
      _processJsonData(cachedData);
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isError = false;
          _isSlowLoading = false;
        });
      }
    }

    // 2. Если данных все еще нет (кэш пуст), включаем загрузку и таймер
    if (_parsedLines.isEmpty) {
      setState(() {
        _isLoading = true;
        _isError = false;
        _isSlowLoading = false;
        _errorMessage = null;
      });

      // Запускаем таймер только если мы реально ждем (нет кэша)
      _loadingTimer = Timer(const Duration(seconds: 3), () {
        if (mounted && _isLoading) {
          setState(() => _isSlowLoading = true);
        }
      });
    }

    try {
      final url = '${AppConfig.baseUrl}/parse?url=${Uri.encodeQueryComponent(widget.url!)}';
      final response = await AppConfig.getWithRetry(url).timeout(
        const Duration(seconds: 60),
        onTimeout: () => throw TimeoutException('Сервер не отвечает'),
      );

      _loadingTimer?.cancel();

      final Map<String, dynamic> freshData = jsonDecode(
        utf8.decode(response.bodyBytes),
      );

      // 3. Сохраняем в кэш
      await CacheService.saveSongData(widget.url!, freshData);

      if (mounted) {
        _processJsonData(freshData);
        setState(() {
          _isLoading = false;
          _isSlowLoading = false;
        });
      }
    } catch (e) {
      _loadingTimer?.cancel();
      if (mounted) {
        // 4. ЕСЛИ ОШИБКА СЕТИ
        if (_parsedLines.isNotEmpty) {
          // Если данные уже есть (из кэша)
          setState(() => _isLoading = false);

          // --- ВОТ ЭТО ДОБАВЛЯЕМ ДЛЯ УВЕДОМЛЕНИЯ ---
          if (!kIsWeb && Platform.isIOS) {
            showCupertinoDialog(
              context: context,
              barrierDismissible: true,
              builder: (ctx) => CupertinoAlertDialog(
                title: const Text("Нет сети"),
                content: const Text("Показана сохраненная версия."),
                actions: [
                  CupertinoDialogAction(
                    child: const Text("OK"),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
            );
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text("Нет сети. Показана сохраненная версия."),
                duration: Duration(seconds: 3),
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
          // ------------------------------------------
        } else {
          // Если данных нет вообще - показываем ошибку
          setState(() {
            _isLoading = false;
            _isError = true;
            _isSlowLoading = false;
            // В вебе SocketException не существует, поэтому используем безопасную проверку
            if (!kIsWeb && e.toString().contains('SocketException')) {
              _errorMessage = 'Нет подключения к интернету';
            } else if (e is TimeoutException) {
              _errorMessage = 'Сервер не отвечает';
            } else {
              _errorMessage = 'Ошибка загрузки (проверьте сеть)';
            }
          });
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // Показываем загрузку только если данных нет совсем
    if (_isLoading && _parsedLines.isEmpty) {
      if (_isSlowLoading) {
        if (!kIsWeb && Platform.isIOS) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const CupertinoActivityIndicator(radius: 14),
                const SizedBox(height: 24),
                const Text(
                  'Загружаем песню...',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 17,
                    color: CupertinoColors.label,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Обычно это занимает пару секунд',
                  style: TextStyle(
                    fontSize: 13,
                    color: CupertinoColors.secondaryLabel,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          );
        }
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 24),
              Text(
                'Загружаем песню...',
                style: theme.textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Обычно это занимает пару секунд',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        );
      }
      return Center(
        child: !kIsWeb && Platform.isIOS
            ? const CupertinoActivityIndicator(radius: 14)
            : const CircularProgressIndicator(),
      );
    }

    // Показываем ошибку только если данных нет совсем
    if (_isError && _parsedLines.isEmpty) {
      if (!kIsWeb && Platform.isIOS) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const CNIcon(
                symbol: CNSymbol('exclamationmark.triangle'),
                color: CupertinoColors.systemRed,
              ),
              const SizedBox(height: 16),
              Text(
                _errorMessage ?? 'Ошибка загрузки',
                style: const TextStyle(color: CupertinoColors.label),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              CNButton(label: 'Повторить', onPressed: _loadData),
            ],
          ),
        );
      }
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.broken_image_outlined,
              size: 64,
              color: theme.colorScheme.error,
            ),
            const SizedBox(height: 16),
            Text(
              _errorMessage ?? 'Ошибка загрузки',
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: _loadData, child: const Text('Повторить')),
          ],
        ),
      );
    }

    final bool hasRomaji = _parsedLines.any((line) {
      final String r = line.romaji.trim();
      final String o = line.original.trim();
      return r.isNotEmpty && r != o;
    });

    final contentBackgroundColor = theme.brightness == Brightness.dark
        ? theme.colorScheme.surfaceContainerHigh
        : theme.colorScheme.surfaceContainerLow;
    final blocks = _groupLines(_parsedLines);

    return Container(
      color: contentBackgroundColor,
      child: ListView.separated(
        padding: EdgeInsets.fromLTRB(16, 16, 16, widget.bottomPadding),
        itemCount: blocks.length + 1,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          if (index == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: !kIsWeb && Platform.isIOS
                          ? CupertinoColors.separator
                          : theme.colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(50),
                      border: Border.all(
                        color: !kIsWeb && Platform.isIOS
                            ? CupertinoColors.transparent
                            : theme.colorScheme.outline.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        GestureDetector(
                          onTap: () => widget.onTransposeChange?.call(
                            widget.transposeLevel - 1,
                          ),
                          child: (!kIsWeb && Platform.isIOS)
                              ? const CNIcon(
                                  symbol: CNSymbol('minus'),
                                  size: 18,
                                )
                              : const Icon(Icons.remove, size: 20),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Text(
                            widget.transposeLevel > 0
                                ? "+${widget.transposeLevel}"
                                : "${widget.transposeLevel}",
                            style: GoogleFonts.roboto(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: (!kIsWeb && Platform.isIOS)
                                  ? CupertinoColors.label
                                  : null,
                            ),
                          ),
                        ),
                        GestureDetector(
                          onTap: () => widget.onTransposeChange?.call(
                            widget.transposeLevel + 1,
                          ),
                          child: (!kIsWeb && Platform.isIOS)
                              ? const CNIcon(symbol: CNSymbol('plus'), size: 18)
                              : const Icon(Icons.add, size: 20),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                ],
              ),
            );
          }

          final block = blocks[index - 1];
          final lineData = block.first;

          if (lineData.isTab) {
            return _buildTabBlock(block, theme);
          }
          if (lineData.isStrumming) {
            return _buildStrummingBlock(lineData, theme);
          }

          final textToRender = (_showRomaji && hasRomaji)
              ? lineData.romaji
              : lineData.original;

          return ChordLyricsLine(
            line: textToRender,
            showChords: _showChords,
            transposeLevel: widget.transposeLevel,
            onChordTap: (rawChord) => widget.onChordTap?.call(rawChord),
          );
        },
      ),
    );
  }

  /// Consecutive tab lines must share one horizontal scroll area to keep the
  /// string columns aligned.
  List<List<SongLine>> _groupLines(List<SongLine> lines) {
    final blocks = <List<SongLine>>[];
    for (final line in lines) {
      if (line.isTab && blocks.isNotEmpty && blocks.last.first.isTab) {
        blocks.last.add(line);
      } else {
        blocks.add([line]);
      }
    }
    return blocks;
  }

  Widget _buildTabBlock(List<SongLine> lines, ThemeData theme) {
    final String text = lines.map((line) => line.original).join('\n');
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
        ),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Text(
          text,
          softWrap: false,
          style: TextStyle(
            fontFamily: 'monospace',
            fontFamilyFallback: const ['Courier New', 'Courier'],
            fontSize: 12.5,
            height: 1.25,
            color: theme.colorScheme.onSurface,
          ),
        ),
      ),
    );
  }

  Widget _buildStrummingBlock(SongLine line, ThemeData theme) {
    final String text = line.original.trim();
    final int colon = text.indexOf(':');
    final String? label = colon > 0 ? text.substring(0, colon).trim() : null;
    final String pattern = colon > 0
        ? text.substring(colon + 1).trim()
        : text;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.tertiaryContainer.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.graphic_eq,
                size: 18,
                color: theme.colorScheme.onTertiaryContainer,
              ),
              const SizedBox(width: 8),
              Text(
                'Бой',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.onTertiaryContainer,
                ),
              ),
              if (label != null && label.toLowerCase() != 'бой') ...[
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onTertiaryContainer.withValues(
                        alpha: 0.7,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Text(
            pattern.isEmpty ? text : pattern,
            style: TextStyle(
              fontFamily: 'monospace',
              fontFamilyFallback: const ['Courier New', 'Courier'],
              fontSize: 18,
              fontWeight: FontWeight.w600,
              letterSpacing: 2,
              color: theme.colorScheme.onTertiaryContainer,
            ),
          ),
        ],
      ),
    );
  }
}
