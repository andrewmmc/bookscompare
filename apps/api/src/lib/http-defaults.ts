// Request headers sent to the bookstores. Store bot filters react to these values, so check a
// live lookup (see AGENTS.md) after changing them.

export const DEFAULT_ACCEPT_LANGUAGE = 'zh-TW,zh;q=0.9,en;q=0.8';

/** Fixed user agent for stores whose firewall expects a consistent browser (Cite, Eslite). */
export const DEFAULT_SCRAPER_USER_AGENT =
  'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/135.0.0.0 Safari/537.36';

// Desktop browsers only: Cloudflare challenges a mobile Safari UA sent with a
// non-Safari TLS fingerprint (seen on Books.com.tw).
/** User agents picked at random when a request sets none. */
export const USER_AGENT_POOL = [
  'Mozilla/5.0 (Macintosh; Intel Mac OS X 14_5) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Safari/605.1.15',
  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
  'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/123.0.0.0 Safari/537.36',
] as const;
