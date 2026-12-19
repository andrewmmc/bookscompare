import assert from 'node:assert/strict';
import test from 'node:test';
import { readFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';

import { parseEsliteSearchResults } from '../src/sources/eslite';

async function readFixture(name: string): Promise<Record<string, unknown>> {
  const filePath = fileURLToPath(new URL(`./fixtures/eslite/${name}`, import.meta.url));

  return JSON.parse(await readFile(filePath, 'utf8')) as Record<string, unknown>;
}

test('parseEsliteSearchResults returns normalized offers from API payload', async () => {
  const payload = await readFixture('found.json');

  assert.deepEqual(parseEsliteSearchResults(payload), [
    {
      sourceId: 'eslite',
      sourceName: '誠品線上',
      sourceProductId: '2683129498002',
      isbn: '9786264560092',
      title: '別送 (新版)',
      productType: '中文書',
      authors: ['鍾文音'],
      publisher: '麥田出版社',
      publicationDate: '2026-04-30',
      summary:
        '現代女目連救母，唐卡畫般眩目燦麗…… 鍾文音寫作生涯的重要轉折點， 活色生香又凌厲殘酷的最新長篇鉅著—— 死與生、空與色，人之大欲所在。 榮獲2021年台灣文學獎‧金典獎‧年度大獎 國藝會長篇小說專案獎助！ 王德威專文導讀 在愛苦之海之涯，人如何孤身而立？ 走回一個人，要跋涉多少長途，要跌倒多少岐路？ 鍾文音這回把前半生關注的「母」題，壯闊成一座令人目眩神迷的榮枯盛景， 彷彿滿山髑髏，都是她的過去色身。 她火力全開，燒盡血淚。以此送別，從此別送。 ／／ 病厄與情慾難分難捨，從病房到摩鐵，從人之將死到欲仙欲死……',
      price: 537,
      currency: 'TWD',
      priceText: '79折 537 元',
      discountRate: 79,
      url: 'https://www.eslite.com/product/10012013192683129498002',
      imageUrl:
        'https://s.eslite.com/b2b/newItem/2026/04/23/15138_112834247_313_mainCoverImage1.jpg',
      badges: ['新書尚未入庫'],
    },
  ]);
});

test('parseEsliteSearchResults strips ebook title markers and keeps ebook type', async () => {
  const payload = await readFixture('found.json');
  const hit = (payload.hits as { hit: Array<{ fields: { name: string } }> }).hit[0];

  assert.ok(hit);

  hit.fields.name = '別送 (新版) (電子書)';

  const [offer] = parseEsliteSearchResults(payload);

  assert.equal(offer?.title, '別送 (新版)');
  assert.equal(offer?.productType, '電子書');
});

test('parseEsliteSearchResults returns empty array for empty payload', async () => {
  assert.deepEqual(parseEsliteSearchResults(await readFixture('not-found.json')), []);
});

test('parseEsliteSearchResults returns no offers when every hit is intentionally excluded', () => {
  assert.deepEqual(
    parseEsliteSearchResults({
      hits: { hit: [{ fields: { is_book: 'no' } }, { fields: { restricted: 'yes' } }] },
    }),
    []
  );
});

test('parseEsliteSearchResults keeps valid offers when another hit is malformed', async (t) => {
  t.mock.method(console, 'warn', () => {});
  const payload = await readFixture('found.json');
  const expected = parseEsliteSearchResults(await readFixture('found.json'));
  const hits = (payload.hits as { hit: unknown[] }).hit;
  hits.push({ fields: { name: 'Malformed result' } });

  assert.deepEqual(parseEsliteSearchResults(payload), expected);
});

test('parseEsliteSearchResults omits missing or impossible publication dates', () => {
  const hit = (id: string, manufacturerDate?: string) => ({
    id,
    fields: {
      name: '書名',
      url: `/product/${id}`,
      manufacturer: ['麥田'],
      final_price: '300',
      ...(manufacturerDate ? { manufacturer_date: manufacturerDate } : {}),
    },
  });

  const offers = parseEsliteSearchResults({
    hits: {
      hit: [hit('a'), hit('b', '00/00/2024'), hit('c', '02/30/2024'), hit('d', '02/29/2024')],
    },
  });

  assert.deepEqual(
    offers.map((offer) => offer.publicationDate),
    [undefined, undefined, undefined, '2024-02-29']
  );
});

test('parseEsliteSearchResults throws when every book hit is malformed', () => {
  assert.throws(
    () =>
      parseEsliteSearchResults({
        hits: {
          hit: [
            {},
            { fields: { is_book: 'no' } },
            {
              fields: {
                url: '/product/1',
                product_photo_url: '/cover.jpg',
                manufacturer: ['麥田'],
              },
            },
            { fields: { name: '書名', product_photo_url: '/cover.jpg', manufacturer: ['麥田'] } },
            { fields: { name: '書名', url: '/product/1', manufacturer: ['麥田'] } },
            { fields: { name: '書名', url: '/product/1', product_photo_url: '/cover.jpg' } },
            {
              fields: {
                name: '書名',
                url: '/product/1',
                product_photo_url: '/cover.jpg',
                manufacturer: ['麥田'],
                manufacturer_date: 'bad date',
              },
            },
            {
              fields: {
                name: '書名',
                url: '/product/1',
                product_photo_url: '/cover.jpg',
                manufacturer: ['麥田'],
                manufacturer_date: '04/30/2026',
              },
            },
            {
              id: 'bad-price',
              fields: {
                name: '書名',
                url: '/product/1',
                product_photo_url: '/cover.jpg',
                manufacturer: ['麥田'],
                manufacturer_date: '04/30/2026',
                final_price: 'not-a-number',
              },
            },
          ],
        },
      }),
    /could not parse any search result rows/
  );
});

test('parseEsliteSearchResults rejects payloads that are not an Eslite search response', () => {
  assert.throws(
    () => parseEsliteSearchResults('<html>not json</html>'),
    /unexpected search payload/
  );
  assert.throws(() => parseEsliteSearchResults({ hits: 'nope' }), /unexpected search payload/);
  assert.throws(() => parseEsliteSearchResults({ hits: { hit: {} } }), /unexpected search payload/);
});

test('parseEsliteSearchResults treats missing or null hits as no results', () => {
  assert.deepEqual(parseEsliteSearchResults({}), []);
  assert.deepEqual(parseEsliteSearchResults({ hits: null }), []);
  assert.deepEqual(parseEsliteSearchResults({ hits: {} }), []);
  assert.deepEqual(parseEsliteSearchResults({ hits: { hit: null } }), []);
});

test('parseEsliteSearchResults handles the current live payload shape', async () => {
  const offers = parseEsliteSearchResults(await readFixture('live-found.json'));

  assert.deepEqual(
    offers.map((offer) => ({
      sourceProductId: offer.sourceProductId,
      isbn: offer.isbn,
      productType: offer.productType,
      price: offer.price,
      priceText: offer.priceText,
      discountRate: offer.discountRate,
      imageUrl: offer.imageUrl,
    })),
    [
      {
        sourceProductId: '2682687908008',
        isbn: '9789861755267',
        productType: '電子書',
        price: 219,
        priceText: '95折 219 元',
        discountRate: 95,
        imageUrl: 'https://s.eslite.com/b2b/newItem/ebook_init/main1_161787.jpg',
      },
      {
        sourceProductId: '2681759319001',
        isbn: '9789861755267',
        productType: '中文書',
        price: 260,
        priceText: '79折 260 元',
        discountRate: 79,
        imageUrl: 'https://s.eslite.com/upload/product/o/2681759319001/ec1760858.jpg',
      },
      {
        sourceProductId: '9789355437211',
        isbn: '9789355437211',
        productType: '外文書',
        price: 1620,
        priceText: '1620 元',
        discountRate: undefined,
        imageUrl: '',
      },
      {
        sourceProductId: '2683095140004',
        isbn: undefined,
        productType: '中文書',
        price: 260,
        priceText: '79折 260 元',
        discountRate: 79,
        imageUrl:
          'https://s.eslite.com/b2b/vendor/vendor177036678796720260206163311/mainCoverImage1_1601023.png',
      },
    ]
  );
});

test('parseEsliteSearchResults treats unclassified hits as books unless marked otherwise', () => {
  const fields = {
    name: '書名',
    url: '/product/1',
    product_photo_url: '/cover.jpg',
    manufacturer: ['麥田'],
    manufacturer_date: '04/30/2026',
    final_price: '100',
    eslite_sn: '1',
  };

  assert.equal(parseEsliteSearchResults({ hits: { hit: [{ fields }] } }).length, 1);
  assert.deepEqual(
    parseEsliteSearchResults({
      hits: {
        hit: [
          { fields: { ...fields, is_book: 'no' } },
          { fields: { ...fields, is_book: 'no', mch: '521BBF300' } },
          { fields: { ...fields, is_book: 'yes', mch: '521BBF300', restricted: 'yes' } },
        ],
      },
    }),
    []
  );
});

test('parseEsliteSearchResults splits packed author strings and drops role labels', () => {
  const fields = {
    name: '書名',
    url: '/product/1',
    product_photo_url: '/cover.jpg',
    manufacturer: ['究竟'],
    manufacturer_date: '10/01/2013',
    final_price: '237',
    eslite_sn: '1',
    mch: '111JJBJBB',
  };
  const authorsFor = (author: string[]) =>
    parseEsliteSearchResults({ hits: { hit: [{ fields: { ...fields, author } }] } })[0]?.authors;

  assert.deepEqual(authorsFor(['岸見一郎/ 古賀史健   追蹤作者']), ['岸見一郎', '古賀史健']);
  assert.deepEqual(authorsFor(['史考特．費滋傑羅; 村上春樹/ 主編']), [
    '史考特．費滋傑羅',
    '村上春樹',
  ]);
  assert.deepEqual(authorsFor(['レイモンド・カ-ヴァ-/著;村上春樹/訳;']), [
    'レイモンド・カ-ヴァ-',
    '村上春樹',
  ]);
  assert.deepEqual(authorsFor(['查理．皮卡、煒煒']), ['查理．皮卡', '煒煒']);
  assert.deepEqual(authorsFor(['王淑華 (小黛)']), ['王淑華 (小黛)']);
  assert.deepEqual(authorsFor(['']), []);
});
