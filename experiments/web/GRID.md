# Responsive CSS Grid on macOS

The [layout milestone](../../vision.txt) now covers a common pattern in article lists, galleries and dashboards. The offline Atlas page in [GridCheck](GridCheck.bend) fits six cards in three columns at 800 CSS px, two at 560 and one at 380. Before this change the same six cards stacked at every width.

```css
main {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(210px, 1fr));
  gap: 14px 12px;
  padding: 0 24px;
}
```

## Scope

- The [worker](GridTemplate.bend) parses the column template once. It participates in the normal inline, embedded and external [cascade](Cascade.bend). Unsupported declarations drop out before comparing priority. A grid with no supported template gets one column. Ordinary groups keep the same wire format.
- [Layout](Grid.bend) resolves lengths against the container at reflow. It supports up to eight explicit tracks mixing lengths and positive `fr` weights (0.01 through 100), or up to 32 equal tracks using `repeat(N, 1fr)` and `repeat(N, minmax(length, 1fr))`. Repeated minimums also accept [auto-fit and auto-fill](https://www.w3.org/TR/css-grid-1/#auto-repeat). Both count gaps. Only auto-fit collapses wholly empty columns. A partial last row keeps the same boundaries as previous rows.
- Table cells with an explicit grid use the grid role and a single table column. Cells are placed in document order and use the existing row renderer. The tallest item sets the row height. Rounding cumulative boundaries keeps widths, backgrounds, link targets and image slots together. The window retains the template for resize. Scrolling reuses the layout and existing pixel cache.
- Limits include 16 levels of grouping and the existing 240-item document budget. Intrinsic minimum sizing, explicit row templates, line placement, spans, named areas, subgrid, dense packing and horizontal scrolling remain open. A minimum wider than the container can still overflow. Use the current [length units and CSS subset](CSS.md).

## Verification

[GridCheck](GridCheck.bend) goes through worker serialization and browser layout. It checks external CSS and importance, hidden items, resize, gaps, partial rows, proportions, invalid input, keyboard order, table-cell grids, padded links, linked image reservations and image arrival. It compares cached scrolling with full redraws across 32 image frames at 2× and 36 mixed frames at 1× and 2×. Existing flex, inline and table geometry checks run in the same process.

[GridBench](GridBench.bend) compares a wrapped Flexbox layout on 0.11.1 with Grid on 0.12.0. At 800 px both arrange 72 links in 24 rows, each with three 264 px cells and 4 px gutters. Initial PNGs must be byte identical. A second control keeps Flexbox on both revisions. The [saved news and image cases](SVG.md) check pages without grid.

The packaged network helper also fetched a local page with two links. It returned the 210 px minimum and 14 × 12 px gaps in the worker reply. The check used loopback and no visible window.

## Windowless measurements

macOS on Apple silicon, 16 December 2026, Bend `48afbdd3`. Each row compares 0.11.1 → 0.12.0. The [raw records](grid-runs.tsv) keep every movement in execution order. The tables use the final build (`ugrid3`), with 12 pairs per input. Each round reverses both build order and fixture order. No movements were dropped.

Each fresh process performs 128 scrolls of 14 CSS px in four round trips on the same 1600 × 1120 surface. The scroll percentiles pool 1,536 moves per input and version. Other columns show medians across 12 processes. CPU includes user and system time for the full run. Peak RSS is per process. Each link case starts with local HTML and includes parsing, style, serialization, document decoding, layout and first paint. News starts at reply decoding. Gallery load includes cached tiles. These timings exclude network latency, native window launch and Metal presentation.

| Input | Through first draw (ms) | First draw (ms) | Instructions per process (M) |
| --- | ---: | ---: | ---: |
| 72 links, Flex → Grid | 13 → 13 | 7 → 7 | 12038 → 12065 |
| News, logo | 23 → 23.5 | 13 → 13 | 14966 → 15008 |
| PNG and JPEG | 17.5 → 17.5 | 3 → 3 | 9598 → 9648 |
| 72 links, Flex → Flex | 13 → 13 | 7 → 6.5 | 12139 → 12045 |
| News, no logo | 24 → 23 | 13 → 12 | 15007 → 14920 |
| Four repeated pairs | 17 → 17 | 3 → 3 | 6832 → 6908 |

| Input | Pairs | Scroll p50 / p95 / p99 / max (ms) | >16 ms | Total scroll (ms) | CPU (ms) | Peak RSS (MiB) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 72 links, Flex → Grid | 12 | 3 / 4 / 7 / 17 → 3 / 5 / 7 / 33 | 1 → 5 | 333 → 341.5 | 1465 → 1465 | 21.42 → 21.50 |
| News, logo | 12 | 3 / 6 / 8 / 16 → 3 / 6 / 8 / 24 | 0 → 1 | 466 → 495 | 2030 → 2045 | 26.70 → 26.91 |
| PNG and JPEG | 12 | 2 / 4 / 5 / 10 → 2 / 4 / 5 / 12 | 0 → 0 | 280 → 294 | 1215 → 1250 | 21.80 → 21.66 |
| 72 links, Flex → Flex | 12 | 3 / 5 / 7 / 17 → 2 / 5 / 7 / 13 | 1 → 0 | 367 → 343.5 | 1500 → 1500 | 21.41 → 21.72 |
| News, no logo | 12 | 3 / 5 / 7 / 25 → 3 / 6 / 8 / 11 | 2 → 0 | 459.5 → 415 | 2000 → 1915 | 26.64 → 26.55 |
| Four repeated pairs | 12 | 2 / 3 / 4 / 9 → 2 / 3 / 4 / 16 | 0 → 0 | 208 → 211 | 870 → 880 | 20.35 → 20.56 |

Opening medians varied by at most 1 ms across these inputs. The 72-link Grid case kept the same median opening, scroll, CPU and p99 scroll times. Its p95 moved from 4 to 5 ms and its worst movement from 17 to 33 ms. Peak RSS medians across all six comparisons changed by −0.14 to +0.31 MiB. The window and network executables together grew by 170,480 bytes on disk before packaging.

### Isolating the layout

The `gridonly` series runs the very same 0.12.0 binary on both sides, with 32 alternating pairs. In that series alone, `old` means Flexbox and `new` means Grid. Both initial PNGs had SHA-256 `3c84bd43a4f4601efa8f9ae0f824105da3227c2382491af535aa8abb63c24b92`.

| Input | Pairs | Scroll p50 / p95 / p99 / max (ms) | >16 ms | Total scroll (ms) | CPU (ms) | Peak RSS (MiB) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 72 links, Flex → Grid | 32 | 3 / 5 / 6 / 10 → 3 / 5 / 7 / 28 | 0 → 5 | 393.5 → 393.5 | 1600 → 1580 | 21.64 → 21.85 |

Both modes took 13 ms through first draw and 7 ms for paint at the median. The median total for 128 scrolls was also equal. Grid's median peak RSS was 0.21 MiB higher, with a higher peak in 22 of 32 pairs. Five of 4,096 Grid movements exceeded 16 ms, all in the last return trip of runs 13, 23 and 30. The five slow movements were 24, 28, 19, 26 and 18 ms. Flexbox had none. These small memory and tail costs remain open. Profile the final return trip and separate retained layout from temporary drawing allocations before expanding the grid budget.

### Earlier runs

The same file also preserves two exploratory series before the table-cell and link-padding fixes. `ugrid` ran eight pairs per input. `ugrid2` ran twelve with the starting order reversed and the fixtures rotated. A 51 ms movement with the logo (first series, new build, round 8, move 89) did not repeat at the same point. In round 11 of the second series the old news build reached 139 ms and the new build reached 50 ms on news without the logo and 58 ms on the dense gallery. None of those fixtures uses grid. The data do not establish a cause for these stalls.

Across both preliminary series the 72-link comparison took 14 ms through first paint and 3 ms per movement at the median on both revisions. Median peak RSS was 21.72 → 21.79 MiB. Keep the earlier measurements separate from the final executable.

## Reproduce without opening a window

Use the [pinned compiler, fonts and packages](BROWSING.md#reproduce). Prepare the [saved replies, SVG and gallery tiles](SVG.md#checks-and-reproduction) once. Compile `GridBench.bend` with the same settings against both revisions. Only the benchmark file needs to be copied to the [0.11.1 tree](https://github.com/moganite-apps/WebBrowser/commit/0bbadb6). Keep the two binaries as `GridControl` and `GridReplay` under the same `build/svg` directory.

```sh
mkdir -p build/svg
export BEND_LIB="$PWD/build/hub"
bun ../bend/bend2/main.ts experiments/web/GridCheck.bend -o build/svg/GridCheck
bun ../bend/bend2/main.ts experiments/web/GridBench.bend -o build/svg/GridReplay
build/svg/GridCheck
build/svg/GridControl flex cards dump
build/svg/GridReplay grid cards dump
cmp build/svg/flex-bench.png build/svg/grid-bench.png

for bin in GridControl GridReplay; do
  for page in current prior; do
    build/svg/"$bin" "$page" dump
    mv "build/svg/$page.png" "build/svg/$page-$bin.png"
  done
  for group in gallery dense; do
    build/svg/"$bin" "$group" reuse
  done
done
for page in current prior; do
  cmp "build/svg/$page-GridControl.png" "build/svg/$page-GridReplay.png"
done
```

For timing, alternate the first binary and reverse the fixture order on each round. Use `/usr/bin/time -l` on each command in a fresh process. The news cases take `current time` or `prior time`, galleries take `gallery scroll` or `dense scroll`. The link control takes `flex cards time` on both versions. The Grid comparison takes `flex cards time` on 0.11.1 and `grid cards time` on 0.12.0.
