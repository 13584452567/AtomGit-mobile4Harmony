
export enum MarkdownBlockKind {
  Paragraph = 0,
  Heading = 1,
  Code = 2,
  Quote = 3,
  Rule = 4,
  List = 5,
  Image = 6,
  Table = 7
}

export class MarkdownInline {
  readonly text: string;
  readonly isBold: boolean;
  readonly isItalic: boolean;
  readonly isCode: boolean;
  readonly link: string;

  constructor(text: string, isBold: boolean, isItalic: boolean, isCode: boolean, link: string) {
    this.text = text;
    this.isBold = isBold;
    this.isItalic = isItalic;
    this.isCode = isCode;
    this.link = link;
  }
}

export class MarkdownTableRow {
  readonly cells: string[];

  constructor(cells: string[]) {
    this.cells = cells;
  }
}

export class MarkdownBlock {
  readonly kind: MarkdownBlockKind;
  readonly level: number;
  readonly text: string;
  readonly info: string;
  readonly items: string[];
  readonly rows: MarkdownTableRow[];

  constructor(kind: MarkdownBlockKind, text: string, level: number, info: string,
    items: string[], rows: MarkdownTableRow[]) {
    this.kind = kind;
    this.text = text;
    this.level = level;
    this.info = info;
    this.items = items;
    this.rows = rows;
  }

  static paragraph(text: string): MarkdownBlock {
    return new MarkdownBlock(MarkdownBlockKind.Paragraph, text, 0, '', [], []);
  }

  static heading(level: number, text: string): MarkdownBlock {
    return new MarkdownBlock(MarkdownBlockKind.Heading, text, level, '', [], []);
  }

  static code(text: string, language: string): MarkdownBlock {
    return new MarkdownBlock(MarkdownBlockKind.Code, text, 0, language, [], []);
  }

  static quote(text: string): MarkdownBlock {
    return new MarkdownBlock(MarkdownBlockKind.Quote, text, 0, '', [], []);
  }

  static rule(): MarkdownBlock {
    return new MarkdownBlock(MarkdownBlockKind.Rule, '', 0, '', [], []);
  }

  static list(ordered: boolean, items: string[]): MarkdownBlock {
    return new MarkdownBlock(MarkdownBlockKind.List, '', ordered ? 1 : 0, '', items, []);
  }

  static image(alt: string, url: string): MarkdownBlock {
    return new MarkdownBlock(MarkdownBlockKind.Image, alt, 0, url, [], []);
  }

  static table(rows: MarkdownTableRow[]): MarkdownBlock {
    return new MarkdownBlock(MarkdownBlockKind.Table, '', 0, '', [], rows);
  }
}

function isDigitChar(c: string): boolean {
  const n: number = c.charCodeAt(0);
  return n >= 48 && n <= 57;
}

function isWordChar(c: string): boolean {
  const n: number = c.charCodeAt(0);
  return (n >= 48 && n <= 57) || (n >= 65 && n <= 90) || (n >= 97 && n <= 122);
}

function unorderedMarkerLength(line: string): number {
  const c: string = line.charAt(0);
  if ((c === '-' || c === '*' || c === '+') && line.length > 1 && line.charAt(1) === ' ') {
    return 2;
  }
  return 0;
}

function orderedMarkerLength(line: string): number {
  let i: number = 0;
  while (i < line.length && isDigitChar(line.charAt(i))) {
    i++;
  }
  if (i > 0 && i < line.length && line.charAt(i) === '.' && i + 1 < line.length
    && line.charAt(i + 1) === ' ') {
    return i + 2;
  }
  return 0;
}

function listMarkerLength(line: string): number {
  const unordered: number = unorderedMarkerLength(line);
  if (unordered > 0) {
    return unordered;
  }
  return orderedMarkerLength(line);
}

function isFence(line: string): boolean {
  return line.startsWith('```') || line.startsWith('~~~');
}

function isRule(line: string): boolean {
  if (line.length < 3) {
    return false;
  }
  const c: string = line.charAt(0);
  if (c !== '-' && c !== '*' && c !== '_') {
    return false;
  }
  for (let i: number = 1; i < line.length; i++) {
    if (line.charAt(i) !== c) {
      return false;
    }
  }
  return true;
}

function splitTableRow(line: string): string[] {
  let s: string = line.trim();
  if (s.startsWith('|')) {
    s = s.substring(1);
  }
  if (s.endsWith('|')) {
    s = s.substring(0, s.length - 1);
  }
  const parts: string[] = s.split('|');
  const cells: string[] = [];
  for (const part of parts) {
    cells.push(part.trim());
  }
  return cells;
}

function isTableSeparator(line: string): boolean {
  if (line.indexOf('|') < 0) {
    return false;
  }
  const cells: string[] = splitTableRow(line);
  if (cells.length === 0) {
    return false;
  }
  for (const cell of cells) {
    let c: string = cell;
    if (c.startsWith(':')) {
      c = c.substring(1);
    }
    if (c.endsWith(':')) {
      c = c.substring(0, c.length - 1);
    }
    if (c.length === 0 || c.indexOf('-') < 0) {
      return false;
    }
    for (let i: number = 0; i < c.length; i++) {
      if (c.charAt(i) !== '-') {
        return false;
      }
    }
  }
  return true;
}

function imageOnly(line: string): MarkdownBlock | undefined {
  if (!line.startsWith('![') || !line.endsWith(')')) {
    return undefined;
  }
  const mid: number = line.indexOf('](');
  if (mid < 2) {
    return undefined;
  }
  const alt: string = line.substring(2, mid);
  const url: string = line.substring(mid + 2, line.length - 1);
  if (url.length === 0) {
    return undefined;
  }
  return MarkdownBlock.image(alt, url);
}

function startsBlock(line: string, next: string): boolean {
  if (line.length === 0 || isFence(line) || isRule(line) || line.charAt(0) === '>'
    || line.charAt(0) === '#' || listMarkerLength(line) > 0 || imageOnly(line) !== undefined) {
    return true;
  }
  return line.indexOf('|') >= 0 && next.length > 0 && isTableSeparator(next);
}

export function markdownBlocks(source: string): MarkdownBlock[] {
  const normalized: string = source.split('\r\n').join('\n').split('\r').join('\n');
  const lines: string[] = normalized.split('\n');
  const blocks: MarkdownBlock[] = [];
  let i: number = 0;

  while (i < lines.length) {
    const line: string = lines[i].trim();
    if (line.length === 0) {
      i++;
      continue;
    }

    if (isFence(line)) {
      const marker: string = line.substring(0, 3);
      const language: string = line.substring(3).trim();
      i++;
      const codeLines: string[] = [];
      while (i < lines.length && !lines[i].trim().startsWith(marker)) {
        codeLines.push(lines[i]);
        i++;
      }
      if (i < lines.length) {
        i++;
      }
      blocks.push(MarkdownBlock.code(codeLines.join('\n'), language));
      continue;
    }

    if (line.charAt(0) === '#') {
      let level: number = 0;
      while (level < line.length && level < 6 && line.charAt(level) === '#') {
        level++;
      }
      if (level > 0 && level < line.length && line.charAt(level) === ' ') {
        blocks.push(MarkdownBlock.heading(level, line.substring(level + 1).trim()));
        i++;
        continue;
      }
    }

    if (isRule(line)) {
      blocks.push(MarkdownBlock.rule());
      i++;
      continue;
    }

    if (line.charAt(0) === '>') {
      const quoted: string[] = [];
      while (i < lines.length && lines[i].trim().charAt(0) === '>') {
        let text: string = lines[i].trim().substring(1);
        if (text.startsWith(' ')) {
          text = text.substring(1);
        }
        quoted.push(text);
        i++;
      }
      blocks.push(MarkdownBlock.quote(quoted.join('\n')));
      continue;
    }

    if (line.indexOf('|') >= 0 && i + 1 < lines.length && isTableSeparator(lines[i + 1].trim())) {
      const rows: MarkdownTableRow[] = [];
      rows.push(new MarkdownTableRow(splitTableRow(line)));
      i += 2;
      while (i < lines.length && lines[i].trim().length > 0 && lines[i].indexOf('|') >= 0) {
        rows.push(new MarkdownTableRow(splitTableRow(lines[i])));
        i++;
      }
      blocks.push(MarkdownBlock.table(rows));
      continue;
    }

    if (listMarkerLength(line) > 0) {
      const ordered: boolean = orderedMarkerLength(line) > 0;
      const items: string[] = [];
      while (i < lines.length) {
        const current: string = lines[i].trim();
        if (current.length === 0) {
          break;
        }
        const marker: number = listMarkerLength(current);
        if (marker > 0) {
          let text: string = current.substring(marker);
          if (text.startsWith('[ ] ') || text.startsWith('[x] ') || text.startsWith('[X] ')) {
            text = text.substring(4);
          }
          items.push(text);
          i++;
        } else if (lines[i].startsWith(' ') || lines[i].startsWith('\t')) {
          if (items.length > 0) {
            items[items.length - 1] = items[items.length - 1] + ' ' + current;
          }
          i++;
        } else {
          break;
        }
      }
      blocks.push(MarkdownBlock.list(ordered, items));
      continue;
    }

    const image: MarkdownBlock | undefined = imageOnly(line);
    if (image !== undefined) {
      blocks.push(image);
      i++;
      continue;
    }

    const paragraph: string[] = [line];
    i++;
    while (i < lines.length && lines[i].trim().length > 0) {
      const next: string = i + 1 < lines.length ? lines[i + 1].trim() : '';
      if (startsBlock(lines[i].trim(), next)) {
        break;
      }
      paragraph.push(lines[i].trim());
      i++;
    }
    blocks.push(MarkdownBlock.paragraph(paragraph.join(' ')));
  }

  return blocks;
}

function appendSegments(target: MarkdownInline[], source: MarkdownInline[]): void {
  for (const segment of source) {
    target.push(segment);
  }
}

function styledSegments(src: string, isBold: boolean, isItalic: boolean,
  isCode: boolean, link: string): MarkdownInline[] {
  const out: MarkdownInline[] = [];
  let buffer: string = '';
  let i: number = 0;
  const length: number = src.length;

  while (i < length) {
    const c: string = src.charAt(i);

    if (c === '\\' && i + 1 < length) {
      buffer += src.charAt(i + 1);
      i += 2;
      continue;
    }

    if (!isCode && c === '`') {
      const end: number = src.indexOf('`', i + 1);
      if (end > i + 1) {
        if (buffer.length > 0) {
          out.push(new MarkdownInline(buffer, isBold, isItalic, isCode, link));
          buffer = '';
        }
        out.push(new MarkdownInline(src.substring(i + 1, end), isBold, isItalic, true, ''));
        i = end + 1;
        continue;
      }
    }

    if (!isCode && (src.startsWith('**', i) || src.startsWith('__', i))) {
      const marker: string = src.substring(i, i + 2);
      const end: number = src.indexOf(marker, i + 2);
      if (end > i + 2) {
        if (buffer.length > 0) {
          out.push(new MarkdownInline(buffer, isBold, isItalic, isCode, link));
          buffer = '';
        }
        appendSegments(out,
          styledSegments(src.substring(i + 2, end), true, isItalic, false, link));
        i = end + 2;
        continue;
      }
    }

    if (!isCode && c === '*') {
      const end: number = src.indexOf('*', i + 1);
      if (end > i + 1) {
        if (buffer.length > 0) {
          out.push(new MarkdownInline(buffer, isBold, isItalic, isCode, link));
          buffer = '';
        }
        appendSegments(out,
          styledSegments(src.substring(i + 1, end), isBold, true, false, link));
        i = end + 1;
        continue;
      }
    }

    if (!isCode && c === '_' && (i === 0 || !isWordChar(src.charAt(i - 1)))) {
      const end: number = src.indexOf('_', i + 1);
      if (end > i + 1) {
        if (buffer.length > 0) {
          out.push(new MarkdownInline(buffer, isBold, isItalic, isCode, link));
          buffer = '';
        }
        appendSegments(out,
          styledSegments(src.substring(i + 1, end), isBold, true, false, link));
        i = end + 1;
        continue;
      }
    }

    if (!isCode) {
      let open: number = 0;
      if (src.startsWith('![', i)) {
        open = i + 2;
      } else if (c === '[') {
        open = i + 1;
      }
      if (open > 0) {
        const mid: number = src.indexOf('](', open);
        if (mid > open) {
          const close: number = src.indexOf(')', mid + 2);
          if (close > mid + 2) {
            if (buffer.length > 0) {
              out.push(new MarkdownInline(buffer, isBold, isItalic, isCode, link));
              buffer = '';
            }
            out.push(new MarkdownInline(src.substring(open, mid), isBold, isItalic, false,
              src.substring(mid + 2, close)));
            i = close + 1;
            continue;
          }
        }
      }
    }

    buffer += c;
    i++;
  }

  if (buffer.length > 0) {
    out.push(new MarkdownInline(buffer, isBold, isItalic, isCode, link));
  }
  return out;
}

export function inlineSegments(src: string): MarkdownInline[] {
  return styledSegments(src, false, false, false, '');
}
