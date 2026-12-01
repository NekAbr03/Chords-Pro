"""Shared URL allow-list for source fetching."""
from urllib.parse import urlparse

ALLOWED_SOURCE_HOSTS = ("mychords.net", "ultimate-guitar.com")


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
