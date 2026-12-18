# Embedded CSS on macOS

Open the [W3C HTML guide](https://www.w3.org/MarkUp/Guide/) or [Example Domain](https://example.com/) in [the native browser](BROWSING.md). The former uses percentage margins, centered navigation and colored code. The latter sets a centered column in em, a viewport-relative inset and a light background.

## Scope

- [Styles](StyledHtml.bend) come from HTML `style` attributes and embedded `<style>` elements. Unqualified sheets, `screen`, `all` and [width media queries](MEDIA.md) participate. A page with a table also uses the styled path. A page without these sources or structural layout starts on the [reader path](Html.bend). Eligible [linked styles](EXTERNAL.md) can update it later.
- [Selectors](Cascade.bend) cover type, universal, [compound selectors and direct children](SELECTORS.md), comma lists, `:root`, `:link` and `:any-link` on anchors and areas with an `href`, and mixed descendant and child chains up to four components. The [cascade](https://www.w3.org/TR/css-cascade-5/#cascade-sorting) accounts for importance, inline precedence, [specificity](https://www.w3.org/TR/selectors-4/#specificity-rules) and source order. Unsupported literal values are dropped. [Whole-value variables](VARIABLES.md) resolve after matching, before the worker emits rows. The window reuses the last decoded style only when consecutive blocks have identical serialized values. Selector matching runs in the worker.
- [Values](Values.bend) include opaque hex, opaque [OKLCH](Oklch.bend), integer RGB triples, basic names and the light branch of simple `light-dark()` pairs. [Block layout](WebLayout.bend) uses positive px, pt, em, rem (16 px root), %, vh and auto side margins. It supports width, max-width, margin, padding, background, font size and weight, line height, alignment, underline and `display:none`. The CSS helper resolves [single-unit calculations](CALC.md) such as `font-size:calc(var(--base) * 1.4)` before sending the layout profiles. [CSS images](BACKGROUNDS.md) can decorate empty boxes or [sit behind text and links](UNDERLAY.md) with a position and either an explicit size or [proportional sizing](ASPECT.md) using `cover` and `contain`. The foreground text uses Inter with two weights.
- [Flex containers](FLEX.md) can arrange text, links, [images](IMAGES.md) and nested groups in rows and columns. [Inline layout](INLINE.md) keeps styled words, links and images on a shared line and wraps them together. [HTML tables](TABLES.md) align cells across rows, including links, images and horizontal spans. [CSS Grid](GRID.md) places items in fixed, fractional and responsive columns with gaps. Sibling and attribute selectors, `@supports`, negative margins, web fonts and JavaScript remain unsupported.
- Limits include 32,768 embedded CSS characters, 128 full blocks per sheet plus a [limited extension for linked CSS](EXTERNAL.md), 192 selectors, 64 declarations per block (96 for a standalone `:root`), 16 levels of selector context and font sizes of 8–96 logical pixels. Table structure has a separate limit of 240 group openings per document. This remains a bounded subset of CSS.

## Checks

See [external CSS checks](EXTERNAL.md) and the [windowless selector comparison](SELECTORS.md). Use the [same compiler, packages and fonts](BROWSING.md#reproduce). All test programs and fixtures are Bend. The online run fetches two public pages. The offline test checks hidden content, consecutive styles, link edges, wrapped links, history, reflow and the actual pixels of a colored block. At 2× it compares every visible pixel from the opening and scrolling rasterizers on the same styled input.

```sh
for name in CssCheck StyleViewCheck StyleBench; do
  bun ../bend/bend2/main.ts "experiments/web/$name.bend" -o "build/web/$name"
done
build/web/CssCheck
build/web/StyleViewCheck +RTS --gpu off -RTS
build/web/StyleViewCheck +RTS --gpu-build -RTS
build/web/StyleViewCheck +RTS --gpu on -RTS
build/web/StyleViewCheck +RTS --gpu on -RTS live
build/web/StyleBench +RTS --gpu-build -RTS
/usr/bin/time -l build/web/StyleBench +RTS --gpu on -RTS styled
/usr/bin/time -l build/web/StyleBench +RTS --gpu on -RTS plain
```

## Measurement at revision `0137cda`

[StyleBench](StyleBench.bend) uses the same generated 48 paragraphs at 800 × 560 points and 2× scale. The styled fixture requests the previous reader's column width, text sizes, line heights and gaps. Colors, underlines and the progress line can differ. The plain fixture removes the sheet. To reproduce the earlier binary, put the benchmark from `0137cda` in revision `0b885d0` and substitute `./Html.bend` for `./StyledHtml.bend` in its import.

The load interval covers HTML, CSS, serialization, decode and layout. Paint is the first document raster. Sixteen 64-point scroll steps reuse visible glyphs. Back includes restoring an in-memory document, layout and painting at offset 1,024. The harness combines the worker and window in one process to exclude network variance and process startup. It does not measure presentation or the live app's combined memory. All steps retain stalls. See [raw runs](css-runs.tsv).

### Results on this Mac

Eight alternating pairs per fixture with Metal, after one warm-up per binary. Each timed run starts a fresh process. Times are medians in ms. Scroll p95 uses the nearest rank over 128 steps per column. RSS is the median peak in MiB from `/usr/bin/time -l`.

| Metric | Styled before | Styled final | Plain before | Plain final |
| --- | ---: | ---: | ---: | ---: |
| Load and layout | 12 | 13 | 11 | 11.5 |
| First raster | 12 | 12 | 12 | 12 |
| Load through first raster | 24 | 25.5 | 23 | 23.5 |
| Scroll | 12 | 12 | 12 | 12 |
| Scroll p95 | 21 | 14 | 14 | 13 |
| Back | 27 | 27 | 26 | 26 |
| Back maximum | 44 | 30 | 30 | 27 |
| CPU, user plus system | 955 | 950 | 960 | 935 |
| Peak RSS | 52.7 | 61.4 | 52.6 | 61.5 |

The total adds load and paint within each run before taking the median. The small load cost and higher memory use remain open. The benchmark links the HTML parser, CSS engine and window code together. A similar increase appears on plain input, so the 8.7 MiB difference cannot be assigned to retained styles alone. Measure both application processes on longer sessions before raising limits.

The TSV includes an earlier six-pair series (`After`) before reusing the last decoded style and skipping unused decoration work. A 227 ms Back outlier there did not recur in the final series (`Fast`). Its cause remains unknown. `Before` always uses the old reader. No outliers were removed.

Separately, four alternating pairs of `Navegador +RTS --gpu on -RTS smoke` measured total process lifetime through four native frames and close. Old times were 1,490, 350, 340 and 370 ms. New times were 370, 350, 350 and 350 ms. The first slow launch is unexplained. Median peak RSS went from 98.2 to 100.0 MiB without fetching a page. This small sample cannot establish a launch improvement or rule out stalls.
