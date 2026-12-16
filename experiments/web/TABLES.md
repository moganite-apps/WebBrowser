# HTML tables

The [earlier page check](INLINE.md#five-live-pages) showed the rank, title and comments on Hacker News as separate paragraphs. The goal here is to preserve relationships across columns on desktop and when the window narrows.

## What is supported

- [The network worker](TableSource.bend) retains `table`, `tr`, `th` and `td`, including empty cells. Header cells default to centered bold text. Row groups pass their children and inherited styles through in source order. HTML width, alignment, background, cell padding and spacing hints rank below author CSS. A single CSS `border-spacing` length sets both gaps. `border-collapse:collapse` removes spacing.
- [Layout](Table.bend) measures regular cells once per layout, finds the maximum requested width in each column and shares the available width across all rows. The first 64 px of each requested width are protected when they all fit. A spanning cell uses the sum of its tracks and their internal gaps. The tallest cell sets row height. Nested tables get their own tracks. Resize recomputes widths from the saved document.
- [Placement](WebLayout.bend) translates existing text, backgrounds, image slots and link rectangles together. Empty space in a cell containing a link stays outside its target. The scroll path uses the completed layout and glyph cache.
- This is a bounded subset of the [CSS table model](https://www.w3.org/TR/CSS22/tables.html#auto-table-layout) and [HTML cell model](https://html.spec.whatwg.org/multipage/tables.html#attr-tdth-colspan). Up to 32 columns per table. Invalid or larger spans default to one. Oversized grids fall back to stacked groups. The document stops at 240 table groups or 240 content items and ordinary groups, whichever limit comes first. Both use the existing 16-level depth guard.
- Automatic table width fills available space. Spanning content does not enlarge individual columns. Row spans, column groups, caption positioning, precise minimum widths, baseline alignment, border painting and CSS table roles on arbitrary elements are outside this pass. Very narrow cells can overflow on unbreakable text.

## Reproduce without a window

Use the [pinned compiler, dependencies and prepared fonts](BROWSING.md#reproduce). Rebuild **both** the worker and app when installing. Ordinary groups keep their wire format. New group prefixes encode table spacing, rows and spans in [FlexStyle](FlexStyle.bend). The following commands run only offline checks and replay.

```sh
export BEND_LIB="$PWD/build/hub"
mkdir -p build/table
bun ../bend/bend2/main.ts experiments/web/TableCheck.bend -o build/table/TableCheck
build/table/TableCheck
bun ../bend/bend2/main.ts experiments/web/StyleBench.bend -o build/table/Bench
/usr/bin/time -l build/table/Bench table
/usr/bin/time -l build/table/Bench inline
/usr/bin/time -l build/table/Bench column
```

[TableCheck](TableCheck.bend) writes wide and narrow PNGs at 2×. It checks bare HTML, a linked stylesheet, nested tables, empty and hidden cells, link edges, Tab order, an image link and a spanning background. It compares the cached scroll against every visible pixel of a fresh redraw.


## Page check

On 16 December 2026, both network workers processed the same saved HTML excerpt from [Hacker News](https://news.ycombinator.com/) and fetched its linked CSS. We replayed both responses through the current renderer at 800 × 508 logical pixels plus the address bar, at 2×. The old response had no table structure. The new one encoded 3 tables, 66 rows and 110 cells. Both kept 111 links. The first screen showed 7 complete story titles before and 15 after. Ranks now sit beside titles, with points and comments directly below. The masthead and the first navigation link still touch. The site logo and vote arrows are missing.

The page also exposed two gaps in CSS. [Point lengths](https://www.w3.org/TR/css-values-4/#absolute-lengths) now use 96 px per 72 pt. [Link selectors](https://www.w3.org/TR/selectors-4/#link) `:link` and `:any-link` match anchors with an `href` without querying history. The browser ignores `:visited`. A separate live check reached the styled document with 111 links. Network timing varies and is excluded below.

## Paired measurements

The [memory follow-up](TABLE-MEMORY.md) separates table structure from visible text density and measures the new renderer on the same input.

[Raw results](table-runs.tsv) compare [0.9.3](https://github.com/moganite-apps/WebBrowser/commit/8fc4819) with 0.10.0. Compile the same [StyleBench](StyleBench.bend) from this revision against both trees. Each case has six pairs with alternating order. Each process builds the input, parses, decodes, lays out and draws one page, scrolls 16 times, visits a second page and goes Back to the original offset of 1,024 px. The controls use 48 paragraphs with inline emphasis or a flex column. No network, window or Metal presentation is involved.

| Case | Version | First draw including load (ms) | Scroll median / p95 / max (ms) | Back median / max (ms) | CPU (ms) | Peak RSS (MiB) |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| 30 rows × 3 cells | 0.9.3 | 6.5 | 2 / 3 / 3 | 4 / 4 | 200 | 17.8 |
| 30 rows × 3 cells | 0.10.0 | 12.5 | 4 / 5 / 8 | 9.5 / 10 | 380 | 26.9 |
| Inline | 0.9.3 | 15 | 7 / 8 / 9 | 16 / 16 | 555 | 38.7 |
| Inline | 0.10.0 | 15 | 7 / 8 / 8 | 15.5 / 31 | 545 | 38.8 |
| Flex column | 0.9.3 | 14 | 7 / 8 / 8 | 16 / 17 | 525 | 37.6 |
| Flex column | 0.10.0 | 14 | 7 / 8 / 10 | 16 / 17 | 535 | 37.9 |

The table input is identical but the output changed. The previous layout stacked cells vertically. More text is now visible per frame. The 6 ms increase through first draw and roughly 9 MiB increase in peak RSS include that difference. Isolate the cost of structure from the cost of drawing more glyphs before optimizing. Both controls kept their median load plus draw and scroll times. One inline Back took 31 ms.

Unless noted, values are medians. First draw adds each process's load and paint samples after font preparation. Scroll pools 96 samples per case and version with nearest-rank p95. CPU sums user and system time across the whole process. Wall time, CPU and maximum resident bytes come from `/usr/bin/time -l`. The final TSV field separates moves with vertical bars.
