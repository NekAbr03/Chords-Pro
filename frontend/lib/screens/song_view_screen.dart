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
  final Map<String, GlobalKey> _chordKeys = {};
  int _transposeLevel = 0;

  // PANEL STATE
  final ScrollController _chordScrollController = ScrollController();
  bool _isPanelExpanded = false;
  static const double _panelCollapsedSize = 56.0;
  static const double _panelMarginCollapsed = 16.0;

  bool _isFavorite = false;
  String? _artistImage;
  String? _albumImage;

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
      'album_image': _albumImage,
      'artist_image': _artistImage,
    });
    _checkFavorite();
  }

  void _scrollToChord(String rawChordName) {
    if (_rawUniqueChords.isEmpty) return;

    final BuildContext? chordContext =
        _chordKeys[rawChordName]?.currentContext;
    if (chordContext != null) {
      Scrollable.ensureVisible(
        chordContext,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
        alignment: 0.5,
      );
      return;
    }

    final index = _rawUniqueChords.indexOf(rawChordName);
    if (index == -1) return;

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
    final adaptiveHeight = (screenHeight * 0.21).clamp(150.0, 190.0);

    final contentBg = theme.brightness == Brightness.dark
        ? theme.colorScheme.surfaceContainerHigh
        : theme.colorScheme.surfaceContainerLow;

    final Color appBarBg = theme.brightness == Brightness.dark
        ? theme.scaffoldBackgroundColor
        : theme.colorScheme.surfaceContainerHigh;

    return Scaffold(
      extendBodyBehindAppBar: false,
      backgroundColor: appBarBg,
      appBar: AppBar(
        backgroundColor: appBarBg,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        centerTitle: true,
        title: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
                color: theme.colorScheme.onSurface,
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_artistImage != null) ...[
                  ClipOval(
                    child: Image.network(
                      _artistImage!,
                      width: 20,
                      height: 20,
                      fit: BoxFit.cover,
                      filterQuality: FilterQuality.low,
                      webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
                      errorBuilder: (_, _, _) =>
                          Icon(Icons.person, size: 16, color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                Flexible(
                  child: Text(
                    widget.artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant.withValues(
                        alpha: 0.65,
                      ),
                    ),
                  ),
                ),
              ],
            ),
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
      body: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: Stack(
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
                child: AnimatedSize(
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.bottomCenter,
                  child: _isPanelExpanded
                      ? Container(
                          width: double.infinity,
                          margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(24),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.2),
                                blurRadius: 16,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: _buildExpandedPanel(
                            context,
                            isIOS: false,
                            textColor: theme.colorScheme.onPrimaryContainer,
                          ),
                        )
                      : Container(
                          width: _panelCollapsedSize,
                          height: _panelCollapsedSize,
                          margin: const EdgeInsets.only(
                            right: _panelMarginCollapsed,
                            bottom: _panelMarginCollapsed,
                          ),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.2),
                                blurRadius: 16,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Material(
                            color: Colors.transparent,
                            borderRadius: BorderRadius.circular(16),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: _togglePanel,
                              child: Icon(
                                Icons.music_note,
                                size: 26,
                                color: theme.colorScheme.onPrimaryContainer,
                              ),
                            ),
                          ),
                        ),
                ),
              ),
            ),
          ),
        ],
        ),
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
            setState(() {
              _rawUniqueChords = chords;
              _chordKeys.clear();
            });
          }
        }
      },
      onSongData: (data) {
        final artist = data['artist_image'];
        final album = data['album_image'];
        final String? nextArtist =
            artist is String && artist.isNotEmpty ? artist : null;
        final String? nextAlbum =
            album is String && album.isNotEmpty ? album : null;
        if (!mounted) return;
        if ((nextArtist != null && nextArtist != _artistImage) ||
            (nextAlbum != null && nextAlbum != _albumImage)) {
          setState(() {
            if (nextArtist != null) _artistImage = nextArtist;
            if (nextAlbum != null) _albumImage = nextAlbum;
          });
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
        : theme.textTheme.bodyMedium?.copyWith(color: textColor);

    return Column(
      mainAxisSize: MainAxisSize.min,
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
                  : (textColor ?? theme.colorScheme.onSurfaceVariant)
                        .withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
          child: _rawUniqueChords.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Text('Загрузка...', style: textStyle),
                )
              : SingleChildScrollView(
                  controller: _chordScrollController,
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (
                        int index = 0;
                        index < _rawUniqueChords.length;
                        index++
                      ) ...[
                        if (index > 0) const SizedBox(width: 12),
                        _buildChordCard(
                          context,
                          _rawUniqueChords[index],
                          isIOS: isIOS,
                          textColor: textColor,
                        ),
                      ],
                    ],
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildChordCard(
    BuildContext context,
    String rawName, {
    required bool isIOS,
    Color? textColor,
  }) {
    final theme = Theme.of(context);
    final displayName = MusicTheory.transposeChord(rawName, _transposeLevel);
    final positions = MusicTheory.positionsFor(displayName);

    return GestureDetector(
      onTap: () => _scrollToChord(rawName),
      child: KeyedSubtree(
        key: _chordKeys.putIfAbsent(rawName, () => GlobalKey()),
        child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: isIOS
              ? CupertinoColors.systemBackground.withValues(alpha: 0.1)
              : (textColor ?? theme.colorScheme.onSurface).withValues(
                  alpha: 0.10,
                ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: positions == null
            ? Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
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
      ),
    );
  }
}
