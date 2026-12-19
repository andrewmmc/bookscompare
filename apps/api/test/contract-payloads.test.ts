import assert from 'node:assert/strict';
import test from 'node:test';

import { isBookDetailResponse, isSearchResponse } from '@bookscompare/contracts';

import worker from '../src/index';

import {
  createExecutionContext,
  createTestEnv,
  createTestOffer,
  installFakeCaches,
  stubProviderSearch,
} from './helpers';

const BASE_URL = 'https://bookscompare-api.andrewmmc.workers.dev';

async function fetchJson(path: string): Promise<unknown> {
  const { env } = createTestEnv();
  const context = createExecutionContext();
  const response = await worker.fetch(new Request(`${BASE_URL}${path}`), env, context);
  await Promise.all(context.pending);

  assert.equal(response.status, 200);
  return response.json();
}

test('lookup routes return payloads that pass the contract validators', async (t) => {
  installFakeCaches(t);
  stubProviderSearch(t, 'searchByIsbn', (provider) => async () => [
    createTestOffer(provider, { isbn: '9786267569337' }),
  ]);
  stubProviderSearch(t, 'searchByTitle', (provider) => async (title: string) => [
    createTestOffer(provider, { title, authors: ['作者'] }),
  ]);

  const isbn = await fetchJson('/isbn/9786267569337');
  assert.ok(isBookDetailResponse(isbn));
  assert.equal(isbn.book?.offers.length, 4);

  const search = await fetchJson('/search?q=%E6%9B%B8%E5%90%8D');
  assert.ok(isSearchResponse(search));
  assert.equal(search.books.length, 1);

  const byTitle = await fetchJson(
    '/book/by-title?title=%E6%9B%B8%E5%90%8D&author=%E4%BD%9C%E8%80%85'
  );
  assert.ok(isBookDetailResponse(byTitle));
  assert.notEqual(byTitle.book, null);
});

test('lookup routes without results also pass the contract validators', async (t) => {
  installFakeCaches(t);
  stubProviderSearch(t, 'searchByIsbn', () => async () => []);
  stubProviderSearch(t, 'searchByTitle', () => async () => []);

  assert.ok(isBookDetailResponse(await fetchJson('/isbn/9786267569337')));
  assert.ok(isSearchResponse(await fetchJson('/search?q=nothing')));
  assert.ok(isBookDetailResponse(await fetchJson('/book/by-title?title=nothing')));
});
