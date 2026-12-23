import 'package:cupertino_native_ui/cupertino_native_ui.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../services/favorites_service.dart';
import '../utils/music_theory.dart';
import '../utils/platform_utils.dart';
import '../models/song_models.dart';
import '../widgets/lyrics_render_area.dart';
import '../widgets/guitar_chord_widget.dart';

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
  void dispose() {
    _chordScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (isCupertinoPlatform) {
      return _buildIOSLayout(context);
    }
    return _buildAndroidLayout(context);
  }

  // --- IOS LAYOUT ---
  Widget _buildIOSLayout(BuildContext context) {
    final bgColor = CupertinoDynamicColor.resolve(
      CupertinoColors.systemBackground,
      context,
    );
    final labelColor = CupertinoDynamicColor.resolve(
      CupertinoColors.label,
      context,
    );
    final secondaryColor = CupertinoDynamicColor.resolve(
      CupertinoColors.secondaryLabel,
      context,
    );
    final screenHeight = MediaQuery.of(context).size.height;
    final adaptiveHeight = (screenHeight * 0.22).clamp(150.0, 190.0);

    return CupertinoPageScaffold(
      backgroundColor: bgColor,
      navigationBar: CupertinoNavigationBar(
        backgroundColor: bgColor.withValues(alpha: 0.85),
        middle: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 16,
                color: labelColor,
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_artistImage != null) ...[
                  ClipOval(
                    child: Image.network(
                      _artistImage!,
                      width: 18,
                      height: 18,
                      fit: BoxFit.cover,
                      filterQuality: FilterQuality.low,
                      webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
                      errorBuilder: (_, _, _) => CupertinoSymbolImage(
                        'person.fill',
                        size: 13,
                        color: secondaryColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 5),
                ],
                Flexible(
                  child: Text(
                    widget.artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: secondaryColor,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        trailing: CupertinoNativeButton.icon(
          _isFavorite ? CupertinoSymbols.heartFill : CupertinoSymbols.heart,
          color: _isFavorite ? CupertinoColors.systemRed : labelColor,
          onPressed: _toggleFavorite,
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: SafeArea(
              bottom: false,
              child: _buildSharedBody(
                bottomPadding: _isPanelExpanded
                    ? adaptiveHeight + 36
                    : _panelCollapsedSize + 36,
                contentBackgroundColor: bgColor,
              ),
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
                  duration: const Duration(milliseconds: 280),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.bottomCenter,
                  child: _isPanelExpanded
                      ? Padding(
                          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                          child: SizedBox(
                            width: double.infinity,
                            child: CupertinoNativeGlassContainer(
                              shape: CupertinoGlassShape.roundedRect,
                              cornerRadius: 24,
                              child: _buildExpandedPanel(
                                context,
                                isIOS: true,
                                textColor: labelColor,
                              ),
                            ),
                          ),
                        )
                      : Padding(
                          padding: const EdgeInsets.only(
                            right: _panelMarginCollapsed,
                            bottom: _panelMarginCollapsed,
                          ),
                          child: CupertinoNativeGlassContainer(
                            shape: CupertinoGlassShape.circle,
                            interactive: true,
                            onPressed: _togglePanel,
                            width: _panelCollapsedSize,
                            height: _panelCollapsedSize,
                            icon: CupertinoNativeIcon.named(
                              'music.note.list',
                              size: 22,
                              color: labelColor,
                            ),
                          ),
                        ),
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
    final resolvedLabel = isIOS
        ? CupertinoDynamicColor.resolve(CupertinoColors.label, context)
        : textColor;
    final textStyle = isIOS
        ? TextStyle(fontSize: 14, color: resolvedLabel)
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
                  ? CupertinoDynamicColor.resolve(
                      CupertinoColors.systemGrey,
                      context,
                    ).withValues(alpha: 0.5)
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
                          textColor: resolvedLabel,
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
    final cardColor = isIOS
        ? CupertinoDynamicColor.resolve(
            CupertinoColors.tertiarySystemFill,
            context,
          )
        : (textColor ?? theme.colorScheme.onSurface).withValues(alpha: 0.10);

    return GestureDetector(
      onTap: () => _scrollToChord(rawName),
      child: KeyedSubtree(
        key: _chordKeys.putIfAbsent(rawName, () => GlobalKey()),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: cardColor,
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
