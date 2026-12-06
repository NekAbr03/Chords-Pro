import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart'; // Для kIsWeb
import 'package:flutter/material.dart';
import 'package:cupertino_native/cupertino_native.dart';

import '../services/favorites_service.dart';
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

  void _reloadLibrary() {
    if (!mounted) return;
    setState(() {
      _libraryFuture = _loadLibrary();
    });
  }

  Future<List<Map<String, dynamic>>> _loadLibrary() async {
    return await FavoritesService.getFavorites();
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
    if (!kIsWeb && Platform.isIOS) {
      return _buildIOSLayout(context);
    }
    return _buildAndroidLayout(context);
  }

  Widget _buildIOSLayout(BuildContext context) {
    const String labelHome = "Home";
    const String labelSearch = "Search";
    const String labelSaved = "Saved";

    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
        middle: Text(
          _selectedIndex == 0
              ? labelHome
              : _selectedIndex == 1
              ? labelSearch
              : labelSaved,
        ),
      ),
      child: Stack(
        children: [
          SafeArea(
            bottom: false,
            child: IndexedStack(
              index: _selectedIndex,
              children: [
                HomeTab(
            onChangeTab: _onItemTapped,
            scrollController: _homeScrollController,
          ),
                IgnorePointer(
                  ignoring: _selectedIndex != 1,
                  child: SearchScreen(
                    scrollController: _searchScrollController,
                  ),
                ),
                IgnorePointer(
                  ignoring: _selectedIndex != 2,
                  child: _buildLibraryList(),
                ),
              ],
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: CNTabBar(
              currentIndex: _selectedIndex,
              onTap: _onItemTapped,
              items: const [
                CNTabBarItem(
                  icon: CNSymbol('music.note.house.fill'),
                  label: labelHome,
                ),
                CNTabBarItem(
                  icon: CNSymbol('magnifyingglass'),
                  label: labelSearch,
                ),
                CNTabBarItem(icon: CNSymbol('heart.fill'), label: labelSaved),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAndroidLayout(BuildContext context) {
    final String locale = kIsWeb ? 'ru_RU' : Platform.localeName;
    final bool isRu = locale.startsWith('ru');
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
                if (!kIsWeb && Platform.isIOS) {
                  Navigator.push(
                    context,
                    CupertinoPageRoute(
                      builder: (context) => SongViewScreen(
                        title: song["title"] ?? "Без названия",
                        artist: song["artist"] ?? "Неизвестен",
                        url: song["url"],
                      ),
                    ),
                  ).then((_) => _reloadLibrary());
                } else {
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
                }
              },
            );
          },
        );
      },
    );
  }
}
