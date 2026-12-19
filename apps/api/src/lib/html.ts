const NAMED_HTML_ENTITIES: Record<string, string> = {
  amp: '&',
  gt: '>',
  lt: '<',
  nbsp: ' ',
  quot: '"',
};

function fromCodePoint(codePoint: number, entity: string): string {
  return Number.isInteger(codePoint) && codePoint >= 0 && codePoint <= 0x10ffff
    ? String.fromCodePoint(codePoint)
    : entity;
}

// One pass, so decoded text is never decoded again (`&amp;#39;` stays `&#39;`). Unknown or
// out-of-range entities are kept as they are.
export function decodeHtmlEntities(input: string): string {
  return input.replace(/&(?:#(\d+)|#x([\da-f]+)|([a-z]+));/gi, (entity, decimal, hex, name) => {
    if (decimal) {
      return fromCodePoint(Number(decimal), entity);
    }

    if (hex) {
      return fromCodePoint(parseInt(hex, 16), entity);
    }

    return NAMED_HTML_ENTITIES[name] ?? entity;
  });
}

export function stripTags(input: string): string {
  return decodeHtmlEntities(input.replace(/<[^>]+>/g, ' '))
    .replace(/\s+/g, ' ')
    .trim();
}

export function normalizeWhitespace(input: string): string {
  return input.replace(/\s+/g, ' ').trim();
}

export function normalizeBookTitle(input: string): string {
  return normalizeWhitespace(input)
    .replace(/^\s*(?:【|\[)\s*電子書\s*(?:】|\])\s*/u, '')
    .replace(/\s*[（(]\s*電子書\s*[）)]\s*$/u, '')
    .trim();
}

export function hasEbookTitleMarker(input: string): boolean {
  return /(^\s*(?:【|\[)\s*電子書\s*(?:】|\]))|([（(]\s*電子書\s*[）)]\s*$)/u.test(input);
}

export function toAbsoluteUrl(url: string): string {
  if (url.startsWith('//')) {
    return `https:${url}`;
  }

  return url;
}

export function matchFirst(pattern: RegExp, input: string): string | undefined {
  return pattern.exec(input)?.[1];
}

export function extractAll(pattern: RegExp, input: string): string[] {
  return Array.from(input.matchAll(pattern), (match) => stripTags(match[1] ?? '')).filter(Boolean);
}
