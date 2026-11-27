import { describe, it, expect } from '@ohos/hypium';

import {
  MarkdownBlock,
  MarkdownBlockKind,
  MarkdownInline,
  inlineSegments,
  markdownBlocks
} from '../main/ets/components/MarkdownParser';

export default function markdownParserTest() {
  describe('MarkdownParser', () => {
    it('parses_headings_paragraphs_and_rules', 0, () => {
      const blocks: MarkdownBlock[] = markdownBlocks('# Title\n\nHello world.\n\n---');
      expect(blocks.length).assertEqual(3);
      expect(blocks[0].kind).assertEqual(MarkdownBlockKind.Heading);
      expect(blocks[0].level).assertEqual(1);
      expect(blocks[0].text).assertEqual('Title');
      expect(blocks[1].kind).assertEqual(MarkdownBlockKind.Paragraph);
      expect(blocks[1].text).assertEqual('Hello world.');
      expect(blocks[2].kind).assertEqual(MarkdownBlockKind.Rule);
    });

    it('parses_code_fence_with_language', 0, () => {
      const blocks: MarkdownBlock[] = markdownBlocks('```ts\nconst a = 1;\n```');
      expect(blocks.length).assertEqual(1);
      expect(blocks[0].kind).assertEqual(MarkdownBlockKind.Code);
      expect(blocks[0].info).assertEqual('ts');
      expect(blocks[0].text).assertEqual('const a = 1;');
    });

    it('parses_unordered_and_ordered_lists', 0, () => {
      const blocks: MarkdownBlock[] = markdownBlocks('- one\n- two\n\n1. first\n2. second');
      expect(blocks.length).assertEqual(2);
      expect(blocks[0].kind).assertEqual(MarkdownBlockKind.List);
      expect(blocks[0].level).assertEqual(0);
      expect(blocks[0].items.length).assertEqual(2);
      expect(blocks[1].level).assertEqual(1);
      expect(blocks[1].items.length).assertEqual(2);
    });

    it('parses_quote_table_and_image', 0, () => {
      const source: string = '> quoted\n\n| A | B |\n| --- | --- |\n| 1 | 2 |\n\n![logo](a.png)';
      const blocks: MarkdownBlock[] = markdownBlocks(source);
      expect(blocks.length).assertEqual(3);
      expect(blocks[0].kind).assertEqual(MarkdownBlockKind.Quote);
      expect(blocks[1].kind).assertEqual(MarkdownBlockKind.Table);
      expect(blocks[1].rows.length).assertEqual(2);
      expect(blocks[1].rows[0].cells[1]).assertEqual('B');
      expect(blocks[2].kind).assertEqual(MarkdownBlockKind.Image);
      expect(blocks[2].info).assertEqual('a.png');
    });

    it('normalizes_windows_line_endings', 0, () => {
      const blocks: MarkdownBlock[] = markdownBlocks('## A\r\n\r\ntext\r\n');
      expect(blocks.length).assertEqual(2);
      expect(blocks[0].text).assertEqual('A');
      expect(blocks[1].text).assertEqual('text');
    });

    it('parses_inline_emphasis_code_and_links', 0, () => {
      const segments: MarkdownInline[] = inlineSegments('a **bold** *it* `code` [link](https://x)');
      expect(segments.length).assertEqual(8);
      expect(segments[1].text).assertEqual('bold');
      expect(segments[1].isBold).assertTrue();
      expect(segments[3].text).assertEqual('it');
      expect(segments[3].isItalic).assertTrue();
      expect(segments[5].text).assertEqual('code');
      expect(segments[5].isCode).assertTrue();
      expect(segments[7].link).assertEqual('https://x');
    });

    it('keeps_unclosed_markers_as_literal_text', 0, () => {
      const segments: MarkdownInline[] = inlineSegments('a **unclosed');
      expect(segments.length).assertEqual(1);
      expect(segments[0].text).assertEqual('a **unclosed');
    });
  });
}
