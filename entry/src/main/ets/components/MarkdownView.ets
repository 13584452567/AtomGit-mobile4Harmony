import { Dimens, FontSize, Radius } from './DesignTokens';
import {
  MarkdownBlock,
  MarkdownBlockKind,
  MarkdownInline,
  MarkdownTableRow,
  inlineSegments,
  markdownBlocks
} from './MarkdownParser';

@ComponentV2
export struct MarkdownView {
  @Param source: string = '';
  @Param onOpenLink: (url: string) => void = () => {};
  @Local blocks: MarkdownBlock[] = [];

  aboutToAppear(): void {
    this.blocks = markdownBlocks(this.source);
  }

  @Monitor('source')
  onSourceChange(): void {
    this.blocks = markdownBlocks(this.source);
  }

  private openLink(url: string): void {
    if (url.length > 0) {
      this.onOpenLink(url);
    }
  }

  private headingSize(level: number): number {
    if (level === 1) {
      return FontSize.headline;
    }
    if (level === 2) {
      return 19;
    }
    if (level === 3) {
      return 17;
    }
    return FontSize.bodyLarge;
  }

  @Builder
  inlineSpan(segment: MarkdownInline, size: number, color: ResourceColor): void {
    if (segment.isCode) {
      Span(segment.text)
        .fontSize(size - 1)
        .fontFamily('monospace')
        .fontColor(segment.link.length > 0 ? $r('app.color.ag_accent') : color)
        .onClick(() => {
          this.openLink(segment.link);
        })
    } else {
      Span(segment.text)
        .fontSize(size)
        .fontWeight(segment.isBold ? FontWeight.Bold : FontWeight.Normal)
        .fontStyle(segment.isItalic ? FontStyle.Italic : FontStyle.Normal)
        .fontColor(segment.link.length > 0 ? $r('app.color.ag_accent') : color)
        .decoration(segment.link.length > 0
          ? { type: TextDecorationType.Underline, color: $r('app.color.ag_accent') }
          : { type: TextDecorationType.None, color: Color.Transparent })
        .onClick(() => {
          this.openLink(segment.link);
        })
    }
  }

  @Builder
  inlineText(text: string, size: number, lineHeight: number, bold: boolean,
    color: ResourceColor): void {
    Text() {
      ForEach(inlineSegments(text), (segment: MarkdownInline, index: number) => {
        this.inlineSpan(segment, size, color)
      }, (segment: MarkdownInline, index: number) => index.toString())
    }
    .width('100%')
    .fontSize(size)
    .lineHeight(lineHeight)
    .fontWeight(bold ? FontWeight.Bold : FontWeight.Normal)
    .fontColor(color)
    .textAlign(TextAlign.Start)
  }

  @Builder
  renderList(block: MarkdownBlock): void {
    Column({ space: Dimens.xs }) {
      ForEach(block.items, (item: string, index: number) => {
        Row({ space: Dimens.sm }) {
          Text(block.level === 1 ? (index + 1).toString() + '.' : '•')
            .fontSize(FontSize.body)
            .fontColor($r('app.color.ag_accent'))
            .width(18)
            .textAlign(TextAlign.End)
          Column() {
            this.inlineText(item, FontSize.body, 21, false, $r('app.color.ag_text_primary'))
          }
          .layoutWeight(1)
        }
        .width('100%')
        .alignItems(VerticalAlign.Top)
      }, (item: string, index: number) => index.toString())
    }
    .width('100%')
    .margin({ bottom: Dimens.sm })
  }

  @Builder
  renderTable(block: MarkdownBlock): void {
    Column({ space: 0 }) {
      ForEach(block.rows, (row: MarkdownTableRow, rowIndex: number) => {
        Row() {
          ForEach(row.cells, (cell: string, cellIndex: number) => {
            Text(cell)
              .fontSize(FontSize.caption)
              .fontWeight(rowIndex === 0 ? FontWeight.Bold : FontWeight.Normal)
              .fontColor(rowIndex === 0
                ? $r('app.color.ag_text_primary')
                : $r('app.color.ag_text_secondary'))
              .layoutWeight(1)
              .padding(Dimens.xs)
          }, (cell: string, cellIndex: number) => cellIndex.toString())
        }
        .width('100%')
        .borderRadius(rowIndex === 0 ? Radius.chip : 0)
        .backgroundColor(rowIndex === 0 ? $r('app.color.ag_surface') : Color.Transparent)
      }, (row: MarkdownTableRow, rowIndex: number) => rowIndex.toString())
    }
    .width('100%')
    .margin({ top: Dimens.sm, bottom: Dimens.md })
    .border({ width: 1, color: $r('app.color.ag_card_border') })
    .borderRadius(Radius.chip)
  }

  @Builder
  renderBlock(block: MarkdownBlock): void {
    if (block.kind === MarkdownBlockKind.Heading) {
      Column() {
        this.inlineText(block.text, this.headingSize(block.level),
          this.headingSize(block.level) + 8, true, $r('app.color.ag_text_primary'))
      }
      .width('100%')
      .margin({ top: Dimens.lg, bottom: Dimens.sm })
    } else if (block.kind === MarkdownBlockKind.Code) {
      Column({ space: Dimens.xs }) {
        if (block.info.length > 0) {
          Text(block.info)
            .fontSize(FontSize.caption)
            .fontColor($r('app.color.ag_text_tertiary'))
            .width('100%')
        }
        Text(block.text)
          .fontSize(12)
          .lineHeight(18)
          .fontFamily('monospace')
          .fontColor($r('app.color.ag_text_primary'))
          .width('100%')
          .copyOption(CopyOptions.InApp)
      }
      .width('100%')
      .padding(Dimens.md)
      .margin({ top: Dimens.xs, bottom: Dimens.md })
      .borderRadius(Radius.card)
      .backgroundColor($r('app.color.ag_surface'))
      .border({ width: 1, color: $r('app.color.ag_card_border') })
    } else if (block.kind === MarkdownBlockKind.Quote) {
      Row({ space: Dimens.sm }) {
        Column()
          .width(3)
          .height('100%')
          .borderRadius(2)
          .backgroundColor($r('app.color.ag_accent'))
          .alignSelf(ItemAlign.Stretch)
        Column() {
          this.inlineText(block.text, FontSize.body, 22, false,
            $r('app.color.ag_text_secondary'))
        }
        .layoutWeight(1)
      }
      .width('100%')
      .margin({ top: Dimens.sm, bottom: Dimens.sm })
    } else if (block.kind === MarkdownBlockKind.Rule) {
      Divider()
        .width('100%')
        .color($r('app.color.ag_separator'))
        .margin({ top: Dimens.md, bottom: Dimens.md })
    } else if (block.kind === MarkdownBlockKind.List) {
      this.renderList(block)
    } else if (block.kind === MarkdownBlockKind.Image) {
      Image(block.info)
        .alt(block.text)
        .width('100%')
        .objectFit(ImageFit.Contain)
        .borderRadius(Radius.card)
        .margin({ top: Dimens.sm, bottom: Dimens.md })
    } else if (block.kind === MarkdownBlockKind.Table) {
      this.renderTable(block)
    } else {
      Column() {
        this.inlineText(block.text, FontSize.body, 22, false, $r('app.color.ag_text_primary'))
      }
      .width('100%')
      .margin({ bottom: Dimens.sm })
    }
  }

  build() {
    Column() {
      ForEach(this.blocks, (block: MarkdownBlock, index: number) => {
        this.renderBlock(block)
      }, (block: MarkdownBlock, index: number) => index.toString())
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding({
      left: Dimens.lg,
      right: Dimens.lg,
      top: Dimens.sm,
      bottom: Dimens.xxl
    })
  }
}
