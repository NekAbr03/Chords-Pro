import 'package:cupertino_native_ui/cupertino_native_ui.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart'; // Для kIsWeb
import 'package:flutter/material.dart';

import '../services/favorites_service.dart';
import '../utils/platform_utils.dart';
import '../widgets/adaptive_song_card.dart';
import '../widgets/pill_navigation_bar.dart';
import 'home_tab.dart';
import 'search_screen.dart';
import 'song_view_screen.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _selectedIndex = 0;

  final ScrollController _homeScrollController = ScrollController();
  final ScrollController _searchScrollController = ScrollController();
  final ScrollController _libraryScrollController = ScrollController();
  Future<List<Map<String, dynamic>>>? _libraryFuture;

  @override
  void initState() {
    super.initState();
    _libraryFuture = _loadLibrary();
  }

  @override
  void dispose() {
    _homeScrollController.dispose();
    _searchScrollController.dispose();
    _libraryScrollController.dispose();
    super.dispose();
  }

  void _reloadLibrary() {
    if (!mounted) return;
    setState(() {
      _libraryFuture = _loadLibrary();
    });
  }

  Future<List<Map<String, dynamic>>> _loadLibrary() async {
    return await FavoritesService.getFavorites();
  }

  bool get _isRuLocale {
    if (kIsWeb) return true;
    return WidgetsBinding.instance.platformDispatcher.locale.languageCode ==
        'ru';
  }

  void _onItemTapped(int index) {
    if (_selectedIndex == index) {
      switch (index) {
        case 0:
          if (_homeScrollController.hasClients) {
            _homeScrollController.animateTo(
              0,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOut,
            );
          }
          break;
        case 1:
          if (_searchScrollController.hasClients) {
            _searchScrollController.animateTo(
              0,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOut,
            );
          }
          break;
        case 2:
          if (_libraryScrollController.hasClients) {
            _libraryScrollController.animateTo(
              0,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOut,
            );
          }
          break;
      }
    } else {
      setState(() {
        _selectedIndex = index;
        if (index == 2) _libraryFuture = _loadLibrary();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (isCupertinoPlatform) {
      return _buildIOSLayout(context);
    }
    return _buildAndroidLayout(context);
  }

  Widget _buildIOSLayout(BuildContext context) {
    final bool isRu = _isRuLocale;
    final String labelHome = isRu ? 'Главная' : 'Home';
    final String labelSearch = isRu ? 'Поиск' : 'Search';
    final String labelSaved = isRu ? 'Сохраненные' : 'Saved';

    return CupertinoPageScaffold(
      backgroundColor: CupertinoDynamicColor.resolve(
        CupertinoColors.systemGroupedBackground,
        context,
      ),
      child: Stack(
        children: [
          IndexedStack(
            index: _selectedIndex,
            children: [
              HomeTab(
                onChangeTab: _onItemTapped,
                scrollController: _homeScrollController,
                iosLargeTitle: labelHome,
              ),
              IgnorePointer(
                ignoring: _selectedIndex != 1,
                child: SearchScreen(
                  scrollController: _searchScrollController,
                  iosLargeTitle: labelSearch,
                ),
              ),
              IgnorePointer(
                ignoring: _selectedIndex != 2,
                child: _buildIOSLibraryTab(context, largeTitle: labelSaved),
              ),
            ],
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: CupertinoNativeTabBar(
              currentIndex: _selectedIndex,
              onTap: _onItemTapped,
              activeColor: CupertinoTheme.of(context).primaryColor,
              items: [
                CupertinoNativeTab(
                  id: 'home',
                  title: labelHome,
                  icon: const CupertinoNativeIcon.named(
                    'music.note.house.fill',
                  ),
                ),
                CupertinoNativeTab(
                  id: 'search',
                  title: labelSearch,
                  icon: CupertinoNativeIcon.symbol(
                    CupertinoSymbols.magnifyingglass,
                  ),
                ),
                CupertinoNativeTab(
                  id: 'saved',
                  title: labelSaved,
                  icon: CupertinoNativeIcon.symbol(CupertinoSymbols.heartFill),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIOSLibraryTab(
    BuildContext context, {
    required String largeTitle,
  }) {
    final secondaryColor = CupertinoDynamicColor.resolve(
      CupertinoColors.secondaryLabel,
      context,
    );
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _libraryFuture,
      builder: (context, snapshot) {
        final List<Widget> bodySlivers;

        if (snapshot.hasError) {
          bodySlivers = [
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Не удалось загрузить сохранённые песни',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: secondaryColor, fontSize: 16),
                  ),
                ),
              ),
            ),
          ];
        } else if (!snapshot.hasData) {
          bodySlivers = const [
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: CupertinoNativeActivityIndicator(radius: 14),
              ),
            ),
          ];
        } else if (snapshot.data!.isEmpty) {
          bodySlivers = [
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CupertinoSymbolImage.symbol(
                      CupertinoSymbols.heart,
                      size: 40,
                      color: secondaryColor,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Нет сохраненных песен',
                      style: TextStyle(color: secondaryColor, fontSize: 16),
                    ),
                  ],
                ),
              ),
            ),
          ];
        } else {
          final songs = snapshot.data!;
          bodySlivers = [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 120 + bottomInset),
              sliver: SliverList.builder(
                itemCount: songs.length,
                itemBuilder: (context, index) {
                  final song = songs[index];
                  return AdaptiveSongCard(
                    title: song['title'] ?? 'Без названия',
                    artist: song['artist'] ?? 'Неизвестен',
                    url: song['url'],
                    source: song.containsKey('source_label')
                        ? song['source_label']
                        : null,
                    imageUrl: (song['album_image'] ?? song['artist_image'])
                        ?.toString(),
                    onTap: () {
                      Navigator.push(
                        context,
                        CupertinoPageRoute(
                          builder: (context) => SongViewScreen(
                            title: song['title'] ?? 'Без названия',
                            artist: song['artist'] ?? 'Неизвестен',
                            url: song['url'],
                          ),
                        ),
                      ).then((_) => _reloadLibrary());
                    },
                  );
                },
              ),
            ),
          ];
        }

        return CustomScrollView(
          controller: _libraryScrollController,
          slivers: [
            CupertinoNativeSliverNavigationBar(largeTitle: largeTitle),
            ...bodySlivers,
          ],
        );
      },
    );
  }

  Widget _buildAndroidLayout(BuildContext context) {
    final bool isRu = _isRuLocale;
    final String labelHome = isRu ? "Главная" : "Home";
    final String labelSearch = isRu ? "Поиск" : "Search";
    final String labelSaved = isRu ? "Сохраненные" : "Saved";

    return Scaffold(
      extendBody: true,
      extendBodyBehindAppBar: false,
      appBar: AppBar(
        forceMaterialTransparency: true,
        title: Text(
          _selectedIndex == 0
              ? labelHome
              : _selectedIndex == 1
              ? labelSearch
              : labelSaved,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 32),
        ),
        centerTitle: false,
      ),
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          HomeTab(
            onChangeTab: _onItemTapped,
            scrollController: _homeScrollController,
          ),
          IgnorePointer(
            ignoring: _selectedIndex != 1,
            child: SearchScreen(scrollController: _searchScrollController),
          ),
          IgnorePointer(
            ignoring: _selectedIndex != 2,
            child: _buildLibraryList(),
          ),
        ],
      ),
      bottomNavigationBar: PillNavigationBar(
        selectedIndex: _selectedIndex,
        onTap: _onItemTapped,
        items: [
          PillNavItem(
            icon: Icons.home_outlined,
            selectedIcon: Icons.home,
            label: labelHome,
          ),
          PillNavItem(
            icon: Icons.search_outlined,
            selectedIcon: Icons.search,
            label: labelSearch,
          ),
          PillNavItem(
            icon: Icons.favorite_outline,
            selectedIcon: Icons.favorite,
            label: labelSaved,
          ),
        ],
      ),
    );
  }

  Widget _buildLibraryList() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _libraryFuture,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
            child: Text("Не удалось загрузить сохранённые песни"),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final songs = snapshot.data!;
        if (songs.isEmpty) {
          return const Center(child: Text("Нет сохраненных песен"));
        }

        return ListView.builder(
          controller: _libraryScrollController,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 160),
          itemCount: songs.length,
          itemBuilder: (context, index) {
            final song = songs[index];
            return AdaptiveSongCard(
              title: song["title"] ?? "Без названия",
              artist: song["artist"] ?? "Неизвестен",
              url: song["url"],
              // Проверяем наличие ключа, так как старые сохранения могут его не иметь
              source: song.containsKey('source_label')
                  ? song['source_label']
                  : null,
              imageUrl: (song['album_image'] ?? song['artist_image'])
                  ?.toString(),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => SongViewScreen(
                      title: song["title"] ?? "Без названия",
                      artist: song["artist"] ?? "Неизвестен",
                      url: song["url"],
                    ),
                  ),
                ).then((_) => _reloadLibrary());
              },
            );
          },
        );
      },
    );
  }
}
