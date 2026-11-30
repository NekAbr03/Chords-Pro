from fastapi import FastAPI, HTTPException, Query
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import HTMLResponse
import html
import os
import threading
import time
from typing import Any, Dict, List
from urllib.parse import urlparse

import uvicorn

from scraper import Scraper

app = FastAPI(title="Nano Chords Scraper API (Final)")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    # Wildcard origins and credentials cannot be combined; the API has no auth.
    allow_credentials=False,
    allow_methods=["*"],
    allow_headers=["*"],
)

scraper_service = Scraper()

ALLOWED_SOURCE_HOSTS = ("mychords.net", "ultimate-guitar.com")
CACHE_TTL_SECONDS = {"top": 600.0, "search": 300.0}
_CACHE_MAX_ENTRIES = 256
_cache: Dict[str, tuple[float, Any]] = {}
_cache_lock = threading.Lock()


def _matches_host(host: str, domain: str) -> bool:
    return host == domain or host.endswith("." + domain)


def is_supported_url(url: str) -> bool:
    """Allow only https URLs from the two supported sources."""
    try:
        parsed = urlparse(url)
    except ValueError:
        return False
    if parsed.scheme != "https":
        return False
    host = (parsed.hostname or "").lower().rstrip(".")
    return any(_matches_host(host, domain) for domain in ALLOWED_SOURCE_HOSTS)


def get_parser_method(url: str):
    if not is_supported_url(url):
        return None
    host = (urlparse(url).hostname or "").lower().rstrip(".")
    if _matches_host(host, "mychords.net"):
        return scraper_service.parse_mychords
    return scraper_service.parse_ultimate_guitar


def _cache_get(key: str):
    now = time.monotonic()
    with _cache_lock:
        entry = _cache.get(key)
        if entry is None:
            return None
        expires_at, value = entry
        if expires_at <= now:
            _cache.pop(key, None)
            return None
        return value


def _cache_set(key: str, value: Any, ttl: float) -> None:
    now = time.monotonic()
    with _cache_lock:
        if len(_cache) >= _CACHE_MAX_ENTRIES:
            expired = [k for k, (exp, _) in _cache.items() if exp <= now]
            for k in expired:
                _cache.pop(k, None)
            if len(_cache) >= _CACHE_MAX_ENTRIES:
                _cache.clear()
        _cache[key] = (now + ttl, value)


@app.get("/health")
async def health_check():
    return {"status": "ok"}


@app.get("/")
def read_root():
    return {"status": "running"}


@app.get("/search", response_model=List[Dict[str, Any]])
def search_songs(q: str = Query(..., min_length=1, max_length=120)):
    """
    Поиск с чередованием результатов (Interleaving).
    """
    query = q.strip()
    if not query:
        raise HTTPException(status_code=400, detail="Empty query")

    cache_key = f"search:{query.lower()}"
    cached = _cache_get(cache_key)
    if cached is not None:
        return cached

    print(f"\n--- API SEARCH: {query} ---")
    results = scraper_service.search_songs(query)
    if results:
        _cache_set(cache_key, results, CACHE_TTL_SECONDS["search"])
    return results


@app.get("/top", response_model=List[Dict[str, Any]])
def get_top_songs():
    """
    Возвращает список популярных песен (Top 100 с Ultimate Guitar).
    """
    cached = _cache_get("top")
    if cached is not None:
        return cached

    print("\n--- API TOP REQUEST ---")
    results = scraper_service.get_top_songs()
    if not results:
        # Не падаем, просто возвращаем пустой список
        print("API: No top songs found.")
        return []
    _cache_set("top", results, CACHE_TTL_SECONDS["top"])
    return results


@app.get("/parse")
def parse_song(url: str = Query(..., max_length=2048)):
    """
    Парсинг песни. Возвращает 404, если песня не найдена или недоступна.
    """
    print(f"\n--- API PARSE: {url} ---")

    parser_method = get_parser_method(url)
    if not parser_method:
        raise HTTPException(status_code=400, detail="Domain not supported")

    # Вызов парсера
    result = parser_method(url)

    # Обработка ситуаций, когда парсер вернул None (404, бан, ошибка парсинга)
    if not result:
        raise HTTPException(status_code=404, detail="Song not found or parsing failed")

    return result


# Debug endpoint is disabled by default and limited to supported hosts.
if os.environ.get("ENABLE_DEBUG_ENDPOINTS") == "1":

    @app.get("/debug/html", response_class=HTMLResponse)
    def get_debug_html(url: str = Query(..., max_length=2048)):
        if not is_supported_url(url):
            raise HTTPException(status_code=400, detail="URL not supported")
        res = scraper_service.fetch_page(url)
        if not res:
            return "<h1>Error or 404</h1>"
        if isinstance(res, (dict, list)):
            return f"<pre>{html.escape(str(res))}</pre>"
        return res


if __name__ == "__main__":
    # Render сам назначит порт через переменную окружения PORT
    port = int(os.environ.get("PORT", 5000))
    uvicorn.run(app, host="0.0.0.0", port=port)
