from curl_cffi import requests
from bs4 import BeautifulSoup
import pykakasi
import re
import json
import sys
import html
import logging
import itertools # Нужно для чередования списков
import time
from urllib.parse import urljoin, quote_plus

from chordpro import parse_tag_content
from mychords_parser import parse_mychords_container
from url_policy import is_supported_url

# Настройка логирования
logging.basicConfig(level=logging.INFO, format='%(levelname)s: %(message)s')

class Romanizer:
    def __init__(self):
        self.kks = pykakasi.kakasi()
        self.kks.setMode("H", "a") 
        self.kks.setMode("K", "a") 
        self.kks.setMode("J", "a") 
        self.kks.setMode("r", "Hepburn") 
        self.converter = self.kks.getConverter()
        # Компилируем регулярку один раз при инициализации
        # Диапазоны: Hiragana, Katakana, CJK Unified Ideographs, Hangul
        self.cjk_pattern = re.compile(r'[\u3040-\u30ff\u4e00-\u9fff\uac00-\ud7af]')

    def contains_cjk(self, text):
        return bool(self.cjk_pattern.search(text))

    def romanize_chordpro_line(self, line):
        # Оптимизация: если нет азиатских символов, возвращаем пустоту
        if not self.contains_cjk(line):
            return ""

        pattern = r'(\{.*?\})'
        parts = re.split(pattern, line)
        processed_parts = []
        for part in parts:
            if re.match(pattern, part):
                processed_parts.append(part)
            else:
                if part.strip():
                    rom = self.converter.do(part).strip()
                    processed_parts.append(rom)
                else:
                    processed_parts.append(part)
        return "".join(processed_parts)

class Scraper:
    def __init__(self):
        self.romanizer = Romanizer()
        # Используем curl_cffi для имитации браузера (TLS fingerprint)
        self.session = requests.Session(impersonate="chrome110")
        self._artist_image_cache = {}
        self.headers = {
            'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
            'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,image/avif,image/webp,image/apng,*/*;q=0.8,application/signed-exchange;v=b3;q=0.7',
            'Accept-Language': 'en-US,en;q=0.9,ru;q=0.8',
            'Accept-Encoding': 'gzip, deflate, br',
            'Connection': 'keep-alive',
            'Upgrade-Insecure-Requests': '1',
            'Sec-Fetch-Dest': 'document',
            'Sec-Fetch-Mode': 'navigate',
            'Sec-Fetch-Site': 'none',
            'Sec-Fetch-User': '?1',
            'Cache-Control': 'max-age=0',
        }
        self.session.headers.update(self.headers)

    def fetch_page(self, url, params=None, extra_headers=None):
        """Универсальный метод для запросов."""
        try:
            headers = self.headers.copy()
            if extra_headers:
                headers.update(extra_headers)
            
            cookies = {'tone': '0'} # tone=0 для MyChords
            
            response = self.session.get(
                url, 
                params=params, 
                timeout=20, 
                headers=headers, 
                cookies=cookies,
                allow_redirects=True
            )
            
            # Если 404, просто возвращаем None, чтобы не крашить флоу
            if response.status_code == 404:
                logging.warning(f"[FETCH] 404 Not Found: {url}")
                return None
                
            if response.status_code != 200:
                logging.error(f"[FETCH] {response.status_code} Error: {url}")
                # Если 403, пробуем залогировать кусок контента для дебага
                if response.status_code == 403:
                    logging.info(f"[DEBUG] 403 Content: {response.text[:200]}")
                return None

            # Redirects must stay on supported hosts (SSRF protection).
            final_url = str(getattr(response, 'url', '') or '')
            if final_url and not is_supported_url(final_url):
                logging.warning(f"[FETCH] Redirect blocked: {final_url}")
                return None
            
            # Автоматически возвращаем JSON для API запросов
            if 'application/json' in response.headers.get('Content-Type', ''):
                return response.json()
            
            # curl_cffi автоматически декодирует текст
            return response.text

        except Exception as e:
            logging.error(f"[FETCH] Error: {url} -> {e}")
            return None

    # --- AGGREGATION LOGIC (INTERLEAVING) ---

    def search_songs(self, query):
        """
        Агрегирует результаты, чередуя их: [UG_1, MC_1, UG_2, MC_2, ...]
        """
        print(f"\n[AGGREGATOR] Starting search for: '{query}'")
        
        # 1. Получаем результаты параллельно (ну, последовательно в коде)
        ug_results = []
        try:
            ug_results = self.search_ultimate_guitar_list(query)
            print(f"[AGGREGATOR] UG found {len(ug_results)} items")
        except Exception as e:
            logging.error(f"Error in UG search: {e}")

        mc_results = []
        try:
            mc_results = self._search_mychords_api(query)
            print(f"[AGGREGATOR] MyChords found {len(mc_results)} items")
        except Exception as e:
            logging.error(f"Error in MyChords search: {e}")

        # 2. Interleaving (Чередование)
        combined_results = []
        # zip_longest берет элементы по очереди, заполняя дырки None, если один список короче
        for ug, mc in itertools.zip_longest(ug_results, mc_results):
            if ug: combined_results.append(ug)
            if mc: combined_results.append(mc)
        
        print(f"[AGGREGATOR] Total combined results: {len(combined_results)}")
        return combined_results

    # --- SEARCH IMPLEMENTATIONS ---

    @staticmethod
    def _page_items(page_data):
        """UG stores results either under data.tabs/data.results or directly."""
        if not isinstance(page_data, dict):
            return []
        for container in (page_data.get('data'), page_data):
            if not isinstance(container, dict):
                continue
            for key in ('tabs', 'results'):
                items = container.get(key)
                if isinstance(items, list) and items:
                    return items
        return []

    def _song_card(self, item, source_label, source_type):
        """Builds one list item, including covers when UG provides them."""
        card = {
            "title": item.get('song_name'),
            "artist": item.get('artist_name'),
            "url": item.get('tab_url'),
            "source_label": source_label,
            "source_type": source_type,
        }
        album_image = self._cover_url(item.get('album_cover'))
        artist_image = self._cover_url(item.get('artist_cover'))
        if album_image:
            card['album_image'] = album_image
        if artist_image:
            card['artist_image'] = artist_image
        return card

    def _search_mychords_api(self, query):
        """
        Поиск через AJAX Autocomplete API.
        Исправлена обработка словаря suggestions.
        """
        base_url = "https://mychords.net"
        api_url = f"{base_url}/ru/ajax/autocomplete"
        
        headers = {
            'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/121.0.0.0 Safari/537.36',
            'X-Requested-With': 'XMLHttpRequest',
            'Referer': 'https://mychords.net/'
        }
        
        params = {'q': query}
        
        # fetch_page вернет dict
        json_response = self.fetch_page(api_url, params=params, extra_headers=headers)
        
        # Проверка на dict, так как API возвращает объект с ключом suggestions
        if not json_response or not isinstance(json_response, dict):
            return []

        # Извлекаем список подсказок
        suggestions = json_response.get('suggestions', [])
        if not suggestions:
            return []

        results = []
        for item in suggestions:
            # Структура: {"value": "Artist - Song", "data": {"url": "...", "group": "Песни"}}
            item_data = item.get('data', {})
            
            # Фильтруем только песни (там бывают Исполнители и Альбомы)
            if item_data.get('group') != 'Песни':
                continue

            full_text = item.get('value', '')
            relative_url = item_data.get('url', '')
            
            if not relative_url or not full_text:
                continue

            if " - " in full_text:
                artist, title = full_text.split(" - ", 1)
            else:
                artist, title = "Unknown", full_text

            results.append({
                "title": title.strip(),
                "artist": artist.strip(),
                "url": urljoin(base_url, relative_url),
                "source_label": "MyChords",
                "source_type": "mc"
            })
            
        return results

    def search_ultimate_guitar_list(self, query):
        """
        Поиск через search.php (UG код без изменений).
        """
        search_url = "https://www.ultimate-guitar.com/search.php"
        params = {
            'search_type': 'title',
            'value': query
        }
        
        html_content = self.fetch_page(search_url, params=params)
        
        if not html_content or isinstance(html_content, dict): 
            return []

        soup = BeautifulSoup(html_content, 'html.parser')
        store_div = soup.find('div', class_='js-store')
        
        if not store_div or not store_div.has_attr('data-content'):
            return []

        output = []
        try:
            raw_json = html.unescape(store_div['data-content'])
            data = json.loads(raw_json)
            page_data = data.get('store', {}).get('page', {}).get('data', {})
            items = self._page_items(page_data)

            for item in items:
                if not isinstance(item, dict): continue
                
                item_type = item.get('type')
                marketing_type = item.get('marketing_type')
                
                # Исключаем платные/официальные версии
                if marketing_type in ['official', 'TabPro'] or item_type in ['Official', 'Pro']:
                    continue
                
                # Оставляем только Chords и Tab
                if item_type in ['Chords', 'Tab']:
                    output.append(self._song_card(
                        item,
                        "Ultimate Guitar",
                        "ug",
                    ))
                    
        except Exception as e:
            logging.error(f"UG Search JSON parsing error: {e}")
            return []

        return output
    def get_ug_top_songs(self):
        """Получает список популярных песен с Ultimate Guitar."""
        # type=300 (Chords)
        url = "https://www.ultimate-guitar.com/explore?type=300"
        
        html_content = self.fetch_page(url)
        if not html_content or isinstance(html_content, dict): 
            return []

        soup = BeautifulSoup(html_content, 'html.parser')
        store_div = soup.find('div', class_='js-store')
        
        if not store_div or not store_div.has_attr('data-content'):
            return []

        output = []
        try:
            raw_json = html.unescape(store_div['data-content'])
            data = json.loads(raw_json)
            page_data = data.get('store', {}).get('page', {}).get('data', {})
            items = self._page_items(page_data)

            for item in items:
                if not isinstance(item, dict): continue
                
                item_type = item.get('type')
                marketing_type = item.get('marketing_type')
                
                # Исключаем платные/официальные версии
                if marketing_type in ['official', 'TabPro'] or item_type in ['Official', 'Pro']:
                    continue

                if item_type == 'Chords':
                    output.append(self._song_card(
                        item,
                        "Ultimate Guitar",
                        "ug",
                    ))
            return output
        except Exception as e:
            logging.error(f"[TOP-UG] Error parsing: {e}")
            return []

    def get_mychords_top_songs(self):
        """Получает популярные песни с MyChords (fallback)."""
        url = "https://mychords.net/top" # Исправленный URL
        html_content = self.fetch_page(url)
        if not html_content or isinstance(html_content, dict):
            return []

        soup = BeautifulSoup(html_content, 'html.parser')
        results = []
        
        # На MyChords список песен обычно в .b-listing или таблице
        items = soup.find_all('div', class_='b-listing__item')
        if not items:
            # Альтернативный поиск в таблице или по ссылкам
            items = soup.find_all('a', class_='b-listing__item-link')

        for item in items[:50]: # Берем первые 50
            try:
                if item.name == 'a':
                    link = item
                else:
                    link = item.find('a', class_='b-listing__item-link')
                
                if not link: continue
                
                href = link.get('href')
                full_text = link.get_text(strip=True)
                
                if " - " in full_text:
                    artist, title = full_text.split(" - ", 1)
                else:
                    artist, title = "Unknown", full_text

                results.append({
                    "title": title.strip(),
                    "artist": artist.strip(),
                    "url": urljoin("https://mychords.net", href),
                    "source_label": "MyChords",
                    "source_type": "mc"
                })
            except Exception as e:
                logging.debug(f"[TOP-MC] Skipping item: {e}")
                continue
        return results

    def get_top_songs(self):
        """
        Агрегирует топ: пробует UG, если 403 или пусто - берет MyChords.
        """
        print(f"\n[TOP] Fetching popular songs...")
        
        # 1. Пробуем UG
        ug_top = self.get_ug_top_songs()
        if ug_top:
            print(f"[TOP] Found {len(ug_top)} songs on Ultimate Guitar")
            return ug_top
            
        # 2. Если UG не отдал (из-за 403 или пустоты), пробуем MyChords
        print(f"[TOP] UG failed or empty. Falling back to MyChords...")
        mc_top = self.get_mychords_top_songs()
        if mc_top:
            print(f"[TOP] Found {len(mc_top)} songs on MyChords")
            return mc_top
            
        print("[TOP] No popular songs found on any source.")
        return []

    # --- PARSERS ---

    def parse_ultimate_guitar(self, url):
        html_content = self.fetch_page(url)
        if not html_content: return None # Обработка 404/ошибок
        
        soup = BeautifulSoup(html_content, 'html.parser')
        store_div = soup.find('div', class_='js-store')
        if not store_div: return None
        
        try:
            data = json.loads(html.unescape(store_div['data-content']))
            page_data = data.get('store', {}).get('page', {}).get('data', {})
            wiki_tab = page_data.get('tab_view', {}).get('wiki_tab', {})
            content = wiki_tab.get('content', '')
            
            title = page_data.get('tab', {}).get('song_name', 'Unknown')
            artist = page_data.get('tab', {}).get('artist_name', 'Unknown')
            artist_cover = page_data.get('tab', {}).get('artist_cover') or {}
            album_cover = page_data.get('tab', {}).get('album_cover') or {}
            artist_image = self._cover_url(artist_cover)
            album_image = self._cover_url(album_cover)
            if not artist_image:
                artist_image = self._deezer_artist_image(artist)

            if not content: return None

            lines = parse_tag_content(
                content,
                self.romanizer.romanize_chordpro_line,
            )
            return {
                "title": title,
                "artist": artist,
                "artist_image": artist_image,
                "album_image": album_image,
                "lines": lines,
            }
        except Exception as e:
            logging.error(f"[PARSE-UG] Error parsing {url}: {e}")
            return None

    def _cover_url(self, cover):
        if not isinstance(cover, dict):
            return None
        web = cover.get('web_artist_cover') or cover.get('web_album_cover') or {}
        if not isinstance(web, dict):
            return None
        for key in ('large', 'medium', 'small'):
            value = web.get(key)
            if value:
                return value
        return None

    def _deezer_artist_image(self, artist):
        """Fallback artist photo from Deezer's public API (no key)."""
        if not artist or artist == 'Unknown':
            return None

        cache_key = artist.strip().lower()
        cached = self._artist_image_cache.get(cache_key)
        if cached and cached[0] > time.monotonic():
            return cached[1]

        image = None
        try:
            response = self.session.get(
                'https://api.deezer.com/search/artist',
                params={'q': artist, 'limit': 1},
                timeout=8,
            )
            if response.status_code == 200:
                data = response.json()
                items = data.get('data') or []
                if items:
                    image = items[0].get('picture_xl') or items[0].get('picture_big')
        except Exception as e:
            logging.info(f"[DEEZER] artist image failed for {artist}: {e}")

        ttl = 7 * 24 * 3600 if image else 3600
        self._artist_image_cache[cache_key] = (time.monotonic() + ttl, image)
        return image

    def parse_mychords(self, url):
        mc_headers = {'Referer': 'https://mychords.net/'}
        html_content = self.fetch_page(url, extra_headers=mc_headers)
        if not html_content: return None # Обработка 404/ошибок
        
        soup = BeautifulSoup(html_content, 'html.parser')
        
        title_tag = soup.find('title')
        if not title_tag: return None # Если HTML битый

        page_title = title_tag.get_text()
        if " - " in page_title:
            parts = page_title.split(" - ")
            artist, title = parts[0].strip(), parts[1].split(",")[0].strip()
        else:
            artist, title = "Unknown", "Unknown"

        container = soup.find('div', itemprop='text')
        parsed = parse_mychords_container(container)
        lines = [
            {
                "original": item["original"],
                "romaji": self.romanizer.romanize_chordpro_line(item["original"]),
                "type": item["type"],
            }
            for item in parsed
        ]

        if not lines:
            return None

        artist_image = self._deezer_artist_image(artist)
        return {
            "title": title,
            "artist": artist,
            "artist_image": artist_image,
            "lines": lines,
        }

if __name__ == "__main__":
    scraper = Scraper()
    # Тест на чередование
    # Можно передать что-то популярное, чтобы оба источника ответили
    res = scraper.search_songs("Metallica")
    for r in res:
        print(f"[{r['source_label']}] {r['title']}")