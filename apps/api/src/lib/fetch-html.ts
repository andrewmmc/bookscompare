import { fetchWithTimeout } from './fetch-with-timeout';
import { logFetchAttempt } from './logger';

import type { BookSourceId } from '@bookscompare/contracts';

interface FetchHtmlOptions {
  headers?: HeadersInit;
  notFoundStatus?: number;
  errorLabel?: string;
  /** Time limit for the whole call, retries included. */
  timeoutMs?: number;
  retries?: number;
  providerId?: BookSourceId;
}

const DEFAULT_ACCEPT = 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8';

// Desktop browsers only: Cloudflare challenges a mobile Safari UA sent with a
// non-Safari TLS fingerprint (seen on Books.com.tw).
const USER_AGENT_POOL = [
  'Mozilla/5.0 (Macintosh; Intel Mac OS X 14_5) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Safari/605.1.15',
  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
  'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/123.0.0.0 Safari/537.36',
] as const;

function pickUserAgent(): string {
  const index = Math.floor(Math.random() * USER_AGENT_POOL.length);

  return USER_AGENT_POOL[index] ?? USER_AGENT_POOL[0];
}

// 429 is not retried: retrying a rate-limited store right away only extends the block.
function shouldRetryStatus(status: number): boolean {
  return status === 408 || status >= 500;
}

// A retry needs this much of the time limit left to be worth starting.
const MIN_RETRY_BUDGET_MS = 1000;

function applyDefaultHeaders(headers?: HeadersInit): Headers {
  const merged = new Headers(headers);

  if (!merged.has('user-agent')) {
    merged.set('user-agent', pickUserAgent());
  }

  if (!merged.has('accept')) {
    merged.set('accept', DEFAULT_ACCEPT);
  }

  return merged;
}

function backoffDelayMs(attempt: number): number {
  return 100 * 2 ** attempt + Math.floor(Math.random() * 50);
}

export async function fetchHtml(
  url: string,
  options: FetchHtmlOptions = {}
): Promise<string | null> {
  const maxAttempts = Math.max(1, (options.retries ?? 1) + 1);
  const deadline = options.timeoutMs ? Date.now() + options.timeoutMs : undefined;
  let lastError: unknown;

  // Waits before the next attempt, or returns false when no attempt or time is left.
  const prepareRetry = async (attempt: number): Promise<boolean> => {
    if (attempt + 1 >= maxAttempts) {
      return false;
    }

    const delayMs = backoffDelayMs(attempt);
    if (deadline !== undefined && deadline - Date.now() - delayMs < MIN_RETRY_BUDGET_MS) {
      return false;
    }

    await new Promise((resolve) => setTimeout(resolve, delayMs));
    return true;
  };

  for (let attempt = 0; attempt < maxAttempts; attempt += 1) {
    const headers = applyDefaultHeaders(options.headers);
    const startedAt = Date.now();
    const attemptTimeoutMs = deadline === undefined ? undefined : Math.max(1, deadline - startedAt);
    let response: Response;

    try {
      response = await fetchWithTimeout(url, { headers }, attemptTimeoutMs);
    } catch (error) {
      const durationMs = Date.now() - startedAt;
      lastError = error;

      if (options.timeoutMs && error instanceof Error && error.name === 'TimeoutError') {
        lastError = new Error(
          options.errorLabel
            ? `${options.errorLabel} timed out after ${options.timeoutMs}ms.`
            : `Request timed out after ${options.timeoutMs}ms.`,
          { cause: error }
        );
      }

      logFetchAttempt({
        providerId: options.providerId,
        url,
        attempt: attempt + 1,
        durationMs,
        error: lastError instanceof Error ? lastError.message : String(lastError),
      });

      if (await prepareRetry(attempt)) {
        continue;
      }

      throw lastError;
    }

    const durationMs = Date.now() - startedAt;
    logFetchAttempt({
      providerId: options.providerId,
      url,
      attempt: attempt + 1,
      status: response.status,
      durationMs,
    });

    if (options.notFoundStatus && response.status === options.notFoundStatus) {
      return null;
    }

    if (!response.ok) {
      lastError = new Error(
        options.errorLabel
          ? `${options.errorLabel} returned ${response.status}.`
          : `Request failed with ${response.status}.`
      );

      if (shouldRetryStatus(response.status) && (await prepareRetry(attempt))) {
        continue;
      }

      throw lastError;
    }

    return response.text();
  }

  // Should be unreachable; included for type-safety.
  throw lastError ?? new Error('fetchHtml exhausted retries without a response.');
}
