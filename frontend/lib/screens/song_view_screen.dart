import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../services/favorites_service.dart';
import '../utils/music_theory.dart';
import '../models/song_models.dart';
import '../widgets/lyrics_render_area.dart';
import '../widgets/guitar_chord_widget.dart';
import 'package:cupertino_native/cupertino_native.dart';

class SongViewScreen extends StatefulWidget {
  final String title;
  final String artist;
  final String? url;

  const SongViewScreen({
    super.key,
    required this.title,
    required this.artist,
    this.url,
  });

  @override
  State<SongViewScreen> createState() => _SongViewScreenState();
}

class _SongViewScreenState extends State<SongViewScreen> {
  // STATE
  List<String> _rawUniqueChords = [];
  int _transposeLevel = 0;

  // PANEL STATE
  final ScrollController _chordScrollController = ScrollController();
  bool _isPanelExpanded = false;
  static const double _panelCollapsedSize = 56.0;
  static const double _panelMarginCollapsed = 16.0;

  bool _isFavorite = false;

  @override
  void initState() {
    super.initState();
    _checkFavorite();
  }

  Future<void> _checkFavorite() async {
    if (widget.url != null) {
      final isFav = await FavoritesService.isFavorite(widget.url!);
      if (mounted) setState(() => _isFavorite = isFav);
    }
  }

  Future<void> _toggleFavorite() async {
    if (widget.url == null) return;
    await FavoritesService.toggleFavorite({
      'title': widget.title,
      'artist': widget.artist,
      'url': widget.url,
    });
    _checkFavorite();
  }

  void _scrollToChord(String rawChordName) {
    if (_rawUniqueChords.isEmpty) return;
    final index = _rawUniqueChords.indexOf(rawChordName);

    if (index != -1) {
      const itemWidth = 96.0;
      final screenWidth = MediaQuery.of(context).size.width;
      final targetOffset =
          (index * itemWidth) - (screenWidth / 2) + (itemWidth / 2);

      if (_chordScrollController.hasClients) {
        final maxScroll = _chordScrollController.position.maxScrollExtent;
        _chordScrollController.animateTo(
          targetOffset.clamp(0.0, maxScroll),
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
        );
      } else {
        Future.delayed(const Duration(milliseconds: 50), () {
          if (mounted && _chordScrollController.hasClients) {
            final maxScroll = _chordScrollController.position.maxScrollExtent;
            _chordScrollController.animateTo(
              targetOffset.clamp(0.0, maxScroll),
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOut,
            );
          }
        });
      }
    }
  }

  void _onPanelDragUpdate(DragUpdateDetails details) {
    if (_isPanelExpanded && details.delta.dy > 2) {
      setState(() => _isPanelExpanded = false);
    }
  }

  void _togglePanel() {
    setState(() => _isPanelExpanded = !_isPanelExpanded);
  }

  void _onChordTapInternal(String rawChordName) {
    setState(() => _isPanelExpanded = true);
    Future.delayed(const Duration(milliseconds: 350), () {
      if (mounted) {
        _scrollToChord(rawChordName);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb && Platform.isIOS) {
      return _buildIOSLayout(context);
    }
    return _buildAndroidLayout(context);
  }

  // --- IOS LAYOUT ---
  Widget _buildIOSLayout(BuildContext context) {
    final isDark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    final bgColor = isDark
        ? CupertinoColors.black
        : CupertinoColors.systemBackground;
    final screenHeight = MediaQuery.of(context).size.height;
    final adaptiveHeight = (screenHeight * 0.25).clamp(140.0, 180.0);

    return CupertinoPageScaffold(
      backgroundColor: bgColor,
      navigationBar: CupertinoNavigationBar(
        backgroundColor: bgColor.withValues(alpha: 0.9),
        middle: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.title,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: isDark ? CupertinoColors.white : CupertinoColors.black,
              ),
            ),
            Text(
              widget.artist,
              style: const TextStyle(
                fontSize: 12,
                color: CupertinoColors.systemGrey,
              ),
            ),
          ],
        ),
        trailing: CNButton.icon(
          onPressed: _toggleFavorite,
          icon: CNSymbol(
            _isFavorite ? 'heart.fill' : 'heart',
            color: _isFavorite
                ? CupertinoColors.systemRed
                : (isDark ? CupertinoColors.white : CupertinoColors.black),
          ),
        ),
      ),
      child: Stack(
        children: [
          // Body logic
          Positioned.fill(
            child: _buildSharedBody(
              bottomPadding: _isPanelExpanded
                  ? adaptiveHeight + 20
                  : _panelCollapsedSize + 20,
              contentBackgroundColor: bgColor,
            ),
          ),

          // Chord Panel (Native Cupertino Style - No Glass)
          Align(
            alignment: _isPanelExpanded
                ? Alignment.bottomCenter
                : Alignment.bottomRight,
            child: GestureDetector(
              onVerticalDragUpdate: _onPanelDragUpdate,
              onTap: _isPanelExpanded ? null : _togglePanel,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOutCubic,
                width: _isPanelExpanded
                    ? MediaQuery.of(context).size.width
                    : _panelCollapsedSize,
                height: _isPanelExpanded ? adaptiveHeight : _panelCollapsedSize,
                margin: EdgeInsets.only(
                  right: _isPanelExpanded ? 0 : _panelMarginCollapsed,
                  bottom: _isPanelExpanded ? 0 : _panelMarginCollapsed,
                ),
                decoration: BoxDecoration(
                  color: isDark
                      ? CupertinoColors.systemGrey6
                      : CupertinoColors.systemGrey5,
                  borderRadius: _isPanelExpanded
                      ? const BorderRadius.vertical(top: Radius.circular(20))
                      : BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: CupertinoColors.black.withValues(alpha: 0.1),
                      blurRadius: 10,
                      offset: const Offset(0, -2),
                    ),
                  ],
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Offstage(
                      offstage: !_isPanelExpanded,
                      child: _buildExpandedPanel(
                        context,
                        isIOS: true,
                        textColor: isDark
                            ? CupertinoColors.white
                            : CupertinoColors.black,
                      ),
                    ),
                    Visibility(
                      visible: !_isPanelExpanded,
                      child: CNIcon(
                        symbol: const CNSymbol('music.note.list'),
                        color: isDark
                            ? CupertinoColors.white
                            : CupertinoColors.black,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- ANDROID LAYOUT ---
  Widget _buildAndroidLayout(BuildContext context) {
    final theme = Theme.of(context);
    final screenHeight = MediaQuery.of(context).size.height;
    final adaptiveHeight = (screenHeight * 0.26).clamp(170.0, 230.0);

    final contentBg = theme.brightness == Brightness.dark
        ? theme.colorScheme.surfaceContainerHigh
        : theme.colorScheme.surfaceContainerLow;

    return Scaffold(
      extendBodyBehindAppBar: false,
      backgroundColor: contentBg,
      appBar: AppBar(
        backgroundColor: contentBg,
        elevation: 0,
        centerTitle: true,
        title: Column(
          children: [
            Text(widget.title, style: theme.textTheme.titleMedium),
            Text(widget.artist, style: theme.textTheme.bodySmall),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(
              _isFavorite ? Icons.favorite : Icons.favorite_border,
              color: _isFavorite
                  ? Colors.redAccent
                  : theme.colorScheme.onSurface,
            ),
            onPressed: _toggleFavorite,
          ),
        ],
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: _buildSharedBody(
              bottomPadding: _isPanelExpanded ? adaptiveHeight + 24 : 88,
              contentBackgroundColor: contentBg,
            ),
          ),
          SafeArea(
            top: false,
            child: Align(
              alignment: _isPanelExpanded
                  ? Alignment.bottomCenter
                  : Alignment.bottomRight,
              child: GestureDetector(
                onVerticalDragUpdate: _onPanelDragUpdate,
                onTap: _isPanelExpanded ? null : _togglePanel,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutCubic,
                  width: _isPanelExpanded
                      ? MediaQuery.of(context).size.width
                      : 136,
                  height: _isPanelExpanded
                      ? adaptiveHeight
                      : 48,
                  margin: EdgeInsets.only(
                    right: _isPanelExpanded ? 0 : _panelMarginCollapsed,
                    bottom: _isPanelExpanded ? 0 : _panelMarginCollapsed,
                  ),
                  decoration: BoxDecoration(
                    color: _isPanelExpanded
                        ? theme.colorScheme.surfaceContainerHigh
                        : theme.colorScheme.primaryContainer,
                    borderRadius: _isPanelExpanded
                        ? const BorderRadius.vertical(
                            top: Radius.circular(24),
                          )
                        : BorderRadius.circular(16),
                    border: _isPanelExpanded
                        ? null
                        : Border.all(
                            color: theme.colorScheme.outlineVariant.withValues(
                              alpha: 0.5,
                            ),
                          ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.2),
                        blurRadius: 16,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Offstage(
                        offstage: !_isPanelExpanded,
                        child: _buildExpandedPanel(
                          context,
                          isIOS: false,
                          textColor: theme.colorScheme.onSurface,
                        ),
                      ),
                      Visibility(
                        visible: !_isPanelExpanded,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.music_note,
                              size: 22,
                              color: theme.colorScheme.onPrimaryContainer,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Аккорды',
                              style: TextStyle(
                                color: theme.colorScheme.onPrimaryContainer,
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- SHARED BODY ---
  Widget _buildSharedBody({
    required double bottomPadding,
    required Color contentBackgroundColor,
  }) {
    return LyricsRenderArea(
      url: widget.url,
      transposeLevel: _transposeLevel,
      bottomPadding: bottomPadding,
      onTransposeChange: (newLevel) =>
          setState(() => _transposeLevel = newLevel),
      onChordsLoaded: (chords) {
        if (!listEquals(_rawUniqueChords, chords)) {
          if (mounted) {
            setState(() => _rawUniqueChords = chords);
          }
        }
      },
      onChordTap: _onChordTapInternal,
    );
  }

  // Убрал _buildCollapsedButton, так как перенес внутрь _buildSharedBody

  Widget _buildExpandedPanel(
    BuildContext context, {
    required bool isIOS,
    Color? textColor,
  }) {
    final theme = Theme.of(context);
    // Стиль текста
    final textStyle = isIOS
        ? const TextStyle(fontSize: 14, color: CupertinoColors.label)
        : theme.textTheme.bodyMedium;

    return Column(
      children: [
        Container(
          height: 24,
          alignment: Alignment.center,
          child: Container(
            width: 48,
            height: 4,
            decoration: BoxDecoration(
              color: isIOS
                  ? CupertinoColors.systemGrey.withValues(alpha: 0.5)
                  : Theme.of(
                      context,
                    ).colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        Expanded(
          child: _rawUniqueChords.isEmpty
              ? Center(child: Text('Загрузка...', style: textStyle))
              : Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: ListView.separated(
                    controller: _chordScrollController,
                    scrollDirection: Axis.horizontal,
                    itemCount: _rawUniqueChords.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (context, index) {
                      final rawName = _rawUniqueChords[index];
                      final displayName = MusicTheory.transposeChord(
                        rawName,
                        _transposeLevel,
                      );
                      final positions = MusicTheory.positionsFor(displayName);
                      return GestureDetector(
                        onTap: () => _scrollToChord(rawName),
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: isIOS
                                ? CupertinoColors.systemBackground.withValues(
                                    alpha: 0.1,
                                  )
                                : theme.brightness == Brightness.dark
                                ? Colors.white.withValues(alpha: 0.08)
                                : Colors.black.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: positions == null
                              ? Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 16,
                                  ),
                                  child: Text(
                                    displayName,
                                    style: TextStyle(
                                      color: textColor ?? Colors.white,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                )
                              : GuitarChordWidget(
                                  chord: ChordData(displayName, positions),
                                  color: textColor ?? Colors.white,
                                ),
                        ),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }
}
