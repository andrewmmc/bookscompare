import { logParseFailure } from '../lib/logger';
import { sourceMeta } from '../lib/source-meta';

import type { BookOffer, BookSourceId, Currency } from '@bookscompare/contracts';

export { sourceMeta };

export const DEFAULT_CURRENCY: Currency = 'TWD';

interface ParseRowsInput<Row> {
  providerId: BookSourceId;
  requestUrl?: string | undefined;
  rows: Row[];
  getBlock: (row: Row) => string | undefined;
  shouldSkip?: (block: string, row: Row) => boolean;
  parseOffer: (block: string, row: Row) => BookOffer;
  incompleteRowMessage: string;
}

export function parseSearchResultRows<Row>({
  providerId,
  requestUrl,
  rows,
  getBlock,
  shouldSkip,
  parseOffer,
  incompleteRowMessage,
}: ParseRowsInput<Row>): BookOffer[] {
  const results: BookOffer[] = [];
  let failedRows = 0;

  for (const row of rows) {
    const block = getBlock(row);

    if (!block) {
      logParseFailure({
        providerId,
        reason: incompleteRowMessage,
        ...(requestUrl ? { url: requestUrl } : {}),
      });
      failedRows += 1;
      continue;
    }

    if (shouldSkip?.(block, row)) {
      continue;
    }

    try {
      results.push(parseOffer(block, row));
    } catch (error) {
      logParseFailure({
        providerId,
        reason: error instanceof Error ? error.message : String(error),
        ...(requestUrl ? { url: requestUrl } : {}),
      });
      failedRows += 1;
    }
  }

  // Failed rows are logged above. Only fail the store when nothing could be parsed, so one
  // unusual listing does not hide the others.
  if (failedRows > 0 && results.length === 0) {
    throw new Error(`${providerId} parser could not parse any search result rows.`);
  }

  return results;
}

/** Returns `YYYY-MM-DD` when the parts form a real calendar date. */
export function toIsoDate(year: string, month: string, day: string): string | undefined {
  if (!/^\d{4}$/.test(year) || !/^\d{2}$/.test(month) || !/^\d{2}$/.test(day)) {
    return undefined;
  }

  const date = new Date(Date.UTC(Number(year), Number(month) - 1, Number(day)));
  const isRealDate =
    date.getUTCFullYear() === Number(year) &&
    date.getUTCMonth() === Number(month) - 1 &&
    date.getUTCDate() === Number(day);

  return isRealDate ? `${year}-${month}-${day}` : undefined;
}

export function dedupeOffersBySourceProductId(offers: BookOffer[]): BookOffer[] {
  const seen = new Set<string>();

  return offers.filter((offer) => {
    const key = `${offer.sourceId}:${offer.sourceProductId}`;

    if (seen.has(key)) {
      return false;
    }

    seen.add(key);
    return true;
  });
}
