import {
  canonicalizeIsbn,
  isValidIsbn,
  normalizeIsbn,
  type BookOffer,
  type BookDetail,
} from '@bookscompare/contracts';

/**
 * Normalize a string for cluster-key comparison. Lower-cases, collapses
 * whitespace, strips simple punctuation/brackets. Keeps CJK characters as-is.
 */
export function normalizeForClusterKey(input: string): string {
  return (
    input
      .normalize('NFKC')
      .toLowerCase()
      .replace(/[\s\u3000]+/g, ' ')
      .replace(/[()[\]【】（）「」『』:：,，.。!！?？\-—_/\\·‧・•]/g, ' ')
      .replace(/\s+/g, ' ')
      // Stores space CJK titles inconsistently, e.g. "神奇酷科學1：" vs "神奇酷科學 1:".
      .replace(
        / (?=[\p{sc=Han}\p{sc=Hiragana}\p{sc=Katakana}])|(?<=[\p{sc=Han}\p{sc=Hiragana}\p{sc=Katakana}]) /gu,
        ''
      )
      .trim()
  );
}

/**
 * Build a stable cluster key for an offer from its title + first author.
 * Used both during cluster building and when looking up a book by title/author.
 */
export function buildTitleAuthorClusterKey(title: string, author?: string): string {
  const normalizedTitle = normalizeForClusterKey(title);
  // Stores differ on appending the original name, e.g. "詹姆斯．克利爾(James Clear)".
  const normalizedAuthor = author
    ? normalizeForClusterKey(author.replace(/\s*[(（][^()（）]*[)）]\s*/g, ' '))
    : '';

  return `${normalizedTitle}|${normalizedAuthor}`;
}

interface OfferCluster {
  key: string;
  isbn?: string;
  offers: BookOffer[];
}

function pickIsbnFromOffer(offer: BookOffer): string | undefined {
  if (!offer.isbn) {
    return undefined;
  }

  const normalized = normalizeIsbn(offer.isbn);

  return isValidIsbn(normalized) ? (canonicalizeIsbn(normalized) ?? undefined) : undefined;
}

function clusterKeyForOffer(offer: BookOffer): string {
  const isbn = pickIsbnFromOffer(offer);

  if (isbn) {
    return `isbn:${isbn}`;
  }

  return `t:${buildTitleAuthorClusterKey(offer.title, offer.authors[0])}`;
}

/**
 * Group offers from across providers into book clusters.
 *
 * Clustering rule:
 *   1. If two offers share the same valid ISBN, they are the same book.
 *   2. Otherwise, offers with the same normalized (title, firstAuthor) are
 *      treated as the same book.
 *
 * After initial grouping, clusters that share an ISBN are merged together so
 * that title-only clusters can be promoted into ISBN clusters when one of
 * their members is later linked via ISBN.
 */
export function clusterOffersIntoBooks(offers: BookOffer[]): OfferCluster[] {
  const clusters = new Map<string, OfferCluster>();

  for (const offer of offers) {
    const key = clusterKeyForOffer(offer);
    const existing = clusters.get(key);

    if (existing) {
      existing.offers.push(offer);
      if (!existing.isbn) {
        const isbn = pickIsbnFromOffer(offer);
        if (isbn) {
          existing.isbn = isbn;
        }
      }
      continue;
    }

    const isbn = pickIsbnFromOffer(offer);
    clusters.set(key, {
      key,
      ...(isbn ? { isbn } : {}),
      offers: [offer],
    });
  }

  const isbnClustersByTitle = new Map<string, OfferCluster[]>();
  for (const cluster of clusters.values()) {
    if (!cluster.isbn) continue;

    for (const offer of cluster.offers) {
      const titleKey = buildTitleAuthorClusterKey(offer.title, offer.authors[0]);
      const candidates = isbnClustersByTitle.get(titleKey) ?? [];
      if (!candidates.includes(cluster)) candidates.push(cluster);
      isbnClustersByTitle.set(titleKey, candidates);
    }
  }

  for (const [key, cluster] of clusters) {
    if (cluster.isbn || !key.startsWith('t:')) continue;

    const candidates = isbnClustersByTitle.get(key.slice(2));
    if (candidates?.length === 1) {
      candidates[0]!.offers.push(...cluster.offers);
      clusters.delete(key);
    }
  }

  return Array.from(clusters.values());
}

function pickPrimaryOffer(offers: BookOffer[]): BookOffer {
  const sorted = [...offers].sort((left, right) => {
    // Prefer an offer whose summary is non-empty and longer (more useful for detail page).
    const leftSummary = left.summary?.length ?? 0;
    const rightSummary = right.summary?.length ?? 0;

    if (leftSummary !== rightSummary) {
      return rightSummary - leftSummary;
    }

    // Prefer the cheapest offer for representative price.
    if (left.price !== right.price) {
      return left.price - right.price;
    }

    return left.title.length - right.title.length;
  });

  return sorted[0]!;
}

function clusterBookId(cluster: OfferCluster): string {
  if (cluster.isbn) {
    return cluster.isbn;
  }

  const primary = pickPrimaryOffer(cluster.offers);

  return `t-${buildTitleAuthorClusterKey(primary.title, primary.authors[0])}`;
}

export function clusterToBookDetail(cluster: OfferCluster): BookDetail {
  const primary = pickPrimaryOffer(cluster.offers);
  const offers = [...cluster.offers].sort((left, right) => left.price - right.price);

  return {
    id: clusterBookId(cluster),
    ...(cluster.isbn ? { isbn: cluster.isbn } : {}),
    title: primary.title,
    authors: primary.authors,
    ...(primary.publisher ? { publisher: primary.publisher } : {}),
    ...(primary.publicationDate ? { publicationDate: primary.publicationDate } : {}),
    imageUrl: primary.imageUrl || offers.find((offer) => offer.imageUrl)?.imageUrl || '',
    summary: primary.summary,
    offers,
  };
}

/**
 * Find the cluster that best matches the given title / author. Used by the
 * by-title detail route to pick the right cluster after re-running search.
 */
export function findClusterByTitleAuthor(
  clusters: OfferCluster[],
  title: string,
  author?: string
): OfferCluster | undefined {
  const targetKey = buildTitleAuthorClusterKey(title, author);

  // Exact match first.
  for (const cluster of clusters) {
    if (
      cluster.offers.some(
        (offer) => buildTitleAuthorClusterKey(offer.title, offer.authors[0]) === targetKey
      )
    ) {
      return cluster;
    }
  }

  // Fall back to title-only when author is unknown.
  if (!author) {
    const targetTitle = normalizeForClusterKey(title);

    for (const cluster of clusters) {
      if (cluster.offers.some((offer) => normalizeForClusterKey(offer.title) === targetTitle)) {
        return cluster;
      }
    }
  }

  return undefined;
}
