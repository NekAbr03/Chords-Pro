import 'dart:convert';
import 'package:cupertino_native_ui/cupertino_native_ui.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_config.dart';
import '../services/cache_service.dart'; // Не забудь импорт
import '../utils/platform_utils.dart';
import '../widgets/adaptive_song_card.dart';
import 'song_view_screen.dart';

class SearchScreen extends StatefulWidget {
  final ScrollController scrollController;
  final String iosLargeTitle;
  const SearchScreen({
    super.key,
    required this.scrollController,
    this.iosLargeTitle = 'Поиск',
  });

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<dynamic> _searchResults = [];
  List<String> _history = [];
  bool _isSearching = false;
  String? _error;
  bool _nothingFound = false;
  int _searchRequestId = 0;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  @override
  void dispose() {
    _searchRequestId++;
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _history = prefs.getStringList('search_history') ?? [];
    });
  }

  Future<void> _addToHistory(String query) async {
    if (query.trim().isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _history.remove(query);
      _history.insert(0, query);
      if (_history.length > 10) _history = _history.sublist(0, 10);
    });
    await prefs.setStringList('search_history', _history);
  }

  Future<void> _removeFromHistory(String query) async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _history.remove(query);
    });
    await prefs.setStringList('search_history', _history);
  }

  Future<void> _performSearch(String query) async {
    if (query.isEmpty) return;
    final int requestId = ++_searchRequestId;
    _addToHistory(query);
    _searchController.text = query;
    FocusManager.instance.primaryFocus?.unfocus();

    setState(() {
      _isSearching = true;
      _error = null;
      _nothingFound = false;
      _searchResults = [];
    });

    try {
      // 1. Пробуем поиск через API
      final url = '${AppConfig.baseUrl}/search?q=${Uri.encodeComponent(query)}';
      final response = await AppConfig.getWithRetry(url);

      final List<dynamic> results = jsonDecode(utf8.decode(response.bodyBytes));

      if (!mounted || requestId != _searchRequestId) return;
      setState(() {
        _searchResults = results;
        _nothingFound = results.isEmpty;
        _isSearching = false;
      });
    } catch (e) {
      if (!mounted || requestId != _searchRequestId) return;
      // 2. Если API недоступен, ищем локально
      final localResults = CacheService.searchLocalSongs(query);

      if (localResults.isNotEmpty) {
        setState(() {
          _searchResults = localResults;
          _nothingFound = false;
          _isSearching = false;
        });

        _showOfflineMessage();
      } else {
        // Если и локально пусто, показываем ошибку
        setState(() {
          _isSearching = false;
          _error = "Ошибка подключения.\nПроверьте интернет.";
        });
      }
    }
  }

  void _showOfflineMessage() {
    if (isCupertinoPlatform) {
      showAdaptiveCupertinoAlert(
        context: context,
        title: "Нет сети",
        content: "Поиск выполнен по сохраненным песням.",
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Поиск без интернета. Найдено в кэше."),
          duration: Duration(seconds: 3),
        ),
      );
    }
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
      CupertinoColors.systemGroupedBackground,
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
    final cardBg = CupertinoDynamicColor.resolve(
      CupertinoColors.secondarySystemGroupedBackground,
      context,
    );
    final separatorColor = CupertinoDynamicColor.resolve(
      CupertinoColors.separator,
      context,
    );
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    final List<Widget> bodySlivers;
    if (_isSearching) {
      bodySlivers = const [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(child: CupertinoNativeActivityIndicator(radius: 14)),
        ),
      ];
    } else if (_error != null) {
      bodySlivers = [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(color: labelColor, fontSize: 16),
              ),
            ),
          ),
        ),
      ];
    } else if (_nothingFound) {
      bodySlivers = [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: Text(
              'Ничего не найдено',
              style: TextStyle(color: secondaryColor, fontSize: 16),
            ),
          ),
        ),
      ];
    } else if (_searchResults.isNotEmpty) {
      bodySlivers = [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(16, 4, 16, 120 + bottomInset),
          sliver: SliverList.builder(
            itemCount: _searchResults.length,
            itemBuilder: (context, index) {
              final item = _searchResults[index];
              return AdaptiveSongCard(
                title: item['title'] ?? 'Без названия',
                artist: item['artist'] ?? 'Неизвестен',
                url: item['url'],
                source: item['source_label'],
                imageUrl: (item['album_image'] ?? item['artist_image'])
                    ?.toString(),
                onTap: () {
                  Navigator.of(context)
                      .push(
                        CupertinoPageRoute(
                          builder: (context) => SongViewScreen(
                            title: item['title'] ?? 'Без названия',
                            artist: item['artist'] ?? 'Неизвестен',
                            url: item['url'],
                          ),
                        ),
                      )
                      .then((_) {
                        if (mounted) setState(() {});
                      });
                },
              );
            },
          ),
        ),
      ];
    } else if (_history.isNotEmpty) {
      bodySlivers = [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 16, 8),
            child: Text(
              'Недавние',
              style: TextStyle(
                color: secondaryColor,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 120 + bottomInset),
          sliver: SliverToBoxAdapter(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: ColoredBox(
                color: cardBg,
                child: Column(
                  children: [
                    for (int i = 0; i < _history.length; i++) ...[
                      if (i > 0)
                        Padding(
                          padding: const EdgeInsets.only(left: 44),
                          child: Container(
                            height: 0.5,
                            color: separatorColor,
                          ),
                        ),
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _performSearch(_history[i]),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              CupertinoSymbolImage.symbol(
                                CupertinoSymbols.clock,
                                size: 17,
                                color: secondaryColor,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  _history[i],
                                  style: TextStyle(
                                    color: labelColor,
                                    fontSize: 16,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              CupertinoButton(
                                padding: EdgeInsets.zero,
                                minimumSize: Size.zero,
                                onPressed: () =>
                                    _removeFromHistory(_history[i]),
                                child: CupertinoSymbolImage.symbol(
                                  CupertinoSymbols.xmarkCircleFill,
                                  size: 18,
                                  color: secondaryColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ];
    } else {
      bodySlivers = [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: Text(
              'Введите запрос для поиска',
              style: TextStyle(color: secondaryColor, fontSize: 16),
            ),
          ),
        ),
      ];
    }

    return ColoredBox(
      color: bgColor,
      child: CustomScrollView(
        controller: widget.scrollController,
        slivers: [
          CupertinoNativeSliverNavigationBar(largeTitle: widget.iosLargeTitle),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: CupertinoNativeTextField(
                controller: _searchController,
                placeholder: 'Поиск песен...',
                style: TextStyle(color: labelColor, fontSize: 16),
                prefix: CupertinoNativeIcon.symbol(
                  CupertinoSymbols.magnifyingglass,
                  color: secondaryColor,
                ),
                clearButtonMode: OverlayVisibilityMode.editing,
                textInputAction: TextInputAction.search,
                glass: CupertinoNativeGlass.regular,
                cornerRadius: 14,
                height: 44,
                onSubmitted: _performSearch,
                onChanged: (text) {
                  if (text.isEmpty) {
                    _searchRequestId++;
                    setState(() {
                      _searchResults = [];
                      _error = null;
                      _nothingFound = false;
                    });
                  }
                },
              ),
            ),
          ),
          ...bodySlivers,
        ],
      ),
    );
  }

  // --- ANDROID LAYOUT ---
  Widget _buildAndroidLayout(BuildContext context) {
    final theme = Theme.of(context);
    final bool canPop =
        _searchResults.isEmpty && _searchController.text.isEmpty;

    return PopScope(
      canPop: canPop,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _searchRequestId++;
        setState(() {
          _searchController.clear();
          _searchResults = [];
          _error = null;
          _nothingFound = false;
        });
        FocusManager.instance.primaryFocus?.unfocus();
      },
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: SearchBar(
              controller: _searchController,
              hintText: 'Поиск песен...',
              leading: const Icon(Icons.search),
              trailing: [
                if (_searchController.text.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () {
                      _searchController.clear();
                      _searchRequestId++;
                      setState(() {
                        _searchResults = [];
                        _error = null;
                        _nothingFound = false;
                      });
                      FocusManager.instance.primaryFocus?.unfocus();
                    },
                  ),
              ],
              onSubmitted: _performSearch,
              onChanged: (text) {
                if (text.isEmpty) {
                  _searchRequestId++;
                  setState(() {
                    _searchResults = [];
                    _error = null;
                    _nothingFound = false;
                  });
                }
              },
              elevation: WidgetStateProperty.all(0),
              backgroundColor: WidgetStateProperty.all(
                theme.colorScheme.surfaceContainerHigh,
              ),
            ),
          ),
          Expanded(child: _buildBodyContent()),
        ],
      ),
    );
  }

  // --- ANDROID/WEB BODY CONTENT ---
  Widget _buildBodyContent() {
    if (_isSearching) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Text(
          _error!,
          textAlign: TextAlign.center,
        ),
      );
    }
    if (_nothingFound) {
      return const Center(
        child: Text("Ничего не найдено"),
      );
    }

    if (_searchResults.isNotEmpty) {
      return ListView.builder(
        controller: widget.scrollController,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 160),
        itemCount: _searchResults.length,
        itemBuilder: (context, index) {
          final item = _searchResults[index];
          return AdaptiveSongCard(
            title: item['title'] ?? 'Без названия',
            artist: item['artist'] ?? 'Неизвестен',
            url: item['url'],
            source: item['source_label'],
            imageUrl: (item['album_image'] ?? item['artist_image'])
                ?.toString(),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => SongViewScreen(
                    title: item['title'] ?? 'Без названия',
                    artist: item['artist'] ?? 'Неизвестен',
                    url: item['url'],
                  ),
                ),
              ).then((_) => setState(() {}));
            },
          );
        },
      );
    }

    if (_history.isNotEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 16, 8),
            child: Text(
              "Недавние",
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: Theme.of(context).colorScheme.outline,
              ),
            ),
          ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 160),
              itemCount: _history.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final historyItem = _history[index];
                return ListTile(
                  leading: const Icon(Icons.history, size: 20),
                  title: Text(historyItem),
                  trailing: IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () => _removeFromHistory(historyItem),
                  ),
                  onTap: () => _performSearch(historyItem),
                );
              },
            ),
          ),
        ],
      );
    }
    return const Center(
      child: Text("Введите запрос для поиска"),
    );
  }
}
