# Chords Pro — контекст проекта для агентов

Бриф для AntiGravity, OpenCode и других агентов. Актуально на 23.12.2026.

## Что это

Chords Pro — приложение (Android + веб) для поиска гитарных аккордов и табов
(Ultimate Guitar, MyChords): поиск, транспонирование, аппликатуры, табы, бой,
кэш/офлайн, избранное, обложки и аватары артистов.

- **Backend**: FastAPI (Python), `backend/`, прод `https://chords.nekabr.top`
  (VPS, systemd `chords-pro.service`, `/opt/chords-pro`).
- **Frontend**: Flutter, `frontend/`; Android `com.nekabr.chordspro`,
  веб — GitHub Pages `https://nekabr03.github.io/Chords-Pro/`.
- **Версия**: `1.1.13+16` (`frontend/pubspec.yaml`), GitHub Release `v1.1.13+16`.

## Репозитории и куда пушить

- `origin` — **Entire**: `entire://aws-eu-central-1.entire.io/et/chords-pro/chords-pro`
  (private; чекпоинты сессий, синхронизируются при push в `origin`).
- `github` — **GitHub**: `https://github.com/NekAbr03/Chords-Pro.git`
  (public; Releases, GitHub Pages).
- Пушить в оба: `git push origin master` и `git push github master`; теги так же.
- Ветки: `master` — код; `gh-pages` — собранная веб-версия (руками не править,
  пересобирать из `master`).
- Интеграции Entire (`.entire/`, `.agents/hooks.json`, `.opencode/plugin/entire.ts`)
  коммитить. Активные агенты: `opencode`, `antigravity`.

## Структура

- `backend/main.py` — FastAPI: `/health`, `/top`, `/search`, `/parse`; CORS `*`.
- `backend/scraper.py` — UG + MyChords, `artist_image`/`album_image`,
  Deezer fallback (`api.deezer.com/search/artist`), кэш 7 дней.
- `backend/chordpro.py` — конвертация UG-разметки (`[ch]`, `[tab]`) в ChordPro-строки;
  `parse_tag_content`. `backend/mychords_parser.py`, `backend/url_policy.py`.
- Тесты backend: `backend/test_chordpro.py`, `test_url_policy.py`,
  `test_mychords_parser.py` (20 тестов, stdlib `unittest`).
- `frontend/lib/main.dart` — темы Material You (`dynamic_color`), шрифты, нативный
  `PredictiveBackPageTransitionsBuilder`.
- `frontend/lib/config/app_config.dart` — `API_BASE` (по умолчанию прод).
- `frontend/lib/screens/` — `main_screen.dart` (шелл + вкладки), `home_tab.dart`,
  `search_screen.dart`, `song_view_screen.dart` (экран песни, панель аккордов).
- `frontend/lib/widgets/` — `adaptive_song_card.dart` (карточка с обложкой),
  `lyrics_render_area.dart` (рендер табов/аккордов/строк), `pill_navigation_bar.dart`.
- `frontend/lib/services/` — `cache_service.dart` (Hive-кэш, топ, история),
  `favorites_service.dart` (избранное в SharedPreferences).
- `case/` — генератор Behance-кейса (не в git); `release/` — APK (не в git);
  `DEPLOY-BACKEND.md` — runbook деплоя backend.

## Команды

- Backend-тесты (в `backend/`):
  `python -m unittest test_chordpro.py test_url_policy.py test_mychords_parser.py`
- Frontend: `flutter analyze`, `flutter test` (25 тестов).
- APK: `flutter build apk --release` →
  `frontend/build/app/outputs/flutter-apk/app-release.apk`.
  Версию поднимать в `frontend/pubspec.yaml` (`X.Y.Z+N`).
- Веб: `flutter build web --release --base-href /Chords-Pro/`, затем обновить
  ветку `gh-pages` содержимым `frontend/build/web` (+ `.nojekyll`).
- Деплой backend: только через SSH-агента пользователя по `DEPLOY-BACKEND.md`
  (бэкап → обновление кода → `py_compile` + тесты → `systemctl restart
  chords-pro.service` → `/health` и smoke). Прямого SSH у агента нет.

## Ловушки

- **Кириллица в пути**: проект лежит в `C:\Проекты\Chords Pro`. Flutter-сборка APK
  из этого пути падает на `app.dill` (даже с `android.overridePathCheck=true`).
  APK собирать из ASCII-копии (`robocopy` во временную папку, потом скопировать
  APK обратно). Для старых сессий AntiGravity есть junction
  `C:\Chords Pro` → `C:\Проекты\Chords Pro`.
- **Телефон**: ADB по Wi-Fi, порт меняется; без нужды не дёргать, проверять на
  эмуляторе (`Pixel_8_Pro`, `emulator-5554`). Всплывающие уведомления могут
  перехватывать adb-тапы.
- **Кэши backend**: `/parse` — 1 ч, `/top` — 10 мин, `/search` — 5 мин
  (в памяти процесса, рестарт очищает).
- **Веб-обложки**: часть картинок на `cdn.ustatik.com` в некоторых сетях даёт
  `ERR_CONNECTION_RESET` — это сеть, не приложение.

## Принятые решения

- Цвета — динамические Material You из обоев, без фиксированной брендовой палитры.
- Motion — только стоковый нативный Material 3 Expressive
  (`PredictiveBackPageTransitionsBuilder`); кастомные «усиления» анимаций не добавлять.
- Панель аккордов плавающая, со скруглёнными нижними углами, не обрезается.
- Списки песен показывают обложки (`album_image`/`artist_image`); если картинки
  нет — иконка ноты. На web — `WebHtmlElementStrategy.fallback`.
- Табы: строки вида `[ch]B[/ch]|…` внутри `[tab]` остаются `tab` (фикс Snowman).
- Аватар артиста: UG CDN или Deezer fallback (MyChords; `album_image` у MyChords пустой).
- Старый тег `v1.2.0` (январь 2026) оставлен как исторический; актуальная линия — `1.1.x`.

## Открытые заметки

- `DEPLOY-BACKEND.md`, `DEPLOY-REPORT.md`, `case/`, `release/` не в git.
- Behance-кейс: `https://www.behance.net/gallery/243010045/Chords-Pro-UXUI`
  (10 слайдов, генератор `case/build_case.py`).
- `README.md` частично устарел; актуальный контекст — этот файл.
