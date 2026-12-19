import assert from 'node:assert/strict';
import test from 'node:test';

import { parseSearchResultRows, toIsoDate } from '../src/sources/shared';

import type { BookOffer } from '@bookscompare/contracts';

test('toIsoDate accepts only real calendar dates', () => {
  assert.equal(toIsoDate('2024', '02', '29'), '2024-02-29');
  assert.equal(toIsoDate('2023', '02', '29'), undefined);
  assert.equal(toIsoDate('2024', '00', '10'), undefined);
  assert.equal(toIsoDate('2024', '13', '01'), undefined);
  assert.equal(toIsoDate('24', '01', '01'), undefined);
});

test('parseSearchResultRows skips failed rows and fails only when none parse', (t) => {
  const warnings: string[] = [];
  t.mock.method(console, 'warn', (line: string) => warnings.push(line));
  const parseOffer = (block: string) => {
    if (block === 'bad') {
      throw new Error('bad row');
    }
    return { sourceProductId: block } as BookOffer;
  };
  const input = {
    providerId: 'cite' as const,
    getBlock: (row: string) => row || undefined,
    parseOffer,
    incompleteRowMessage: 'incomplete row',
  };

  assert.deepEqual(
    parseSearchResultRows({ ...input, rows: ['a', 'bad', '', 'b'] }).map(
      (offer) => offer.sourceProductId
    ),
    ['a', 'b']
  );
  assert.equal(warnings.length, 2);
  assert.throws(
    () => parseSearchResultRows({ ...input, rows: ['bad', ''] }),
    /cite parser could not parse any search result rows/
  );
});
