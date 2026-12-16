# Flex layout on macOS

[FlexCheck](FlexCheck.bend) opens the same document at 800 and 380 logical pixels. Its three stories share a row in the wide window and wrap in the narrow one. It also feeds a linked stylesheet through the normal cascade and checks click targets before and after resizing. Both cases run offline.

## Scope

- [Declarations](Declarations.bend) and [the cascade](Cascade.bend) handle `display:flex`, both axes and their reverse directions, `flex-wrap:wrap`, one or two gaps, `justify-content`, `align-items` and `align-self`. Rows use the flex shorthand or separate basis, grow and shrink factors. The layout supports padding, horizontal auto margins, explicit dimensions, `box-sizing:border-box` and relative offsets.
- [The helper](StyledHtml.bend) preserves groups and direct children in source order. Lengths travel with [the document](Content.bend). Resize and history reuse that document. Text measurement and [space distribution](Flex.bend) run during layout, outside the scroll loop. The existing 240-block budget counts group openings. Beyond 16 levels, new groups fall back to the block reader.
- [Layout](WebLayout.bend) translates text, backgrounds, image reservations and links together. [Painting](WebPaint.bend) caches glyphs by line index within the current layout. Two items can start on the same row, and later text can appear higher on the page. Visibility uses actual coordinates.
- This is a subset of [CSS Flexible Box Layout](https://www.w3.org/TR/css-flexbox-1/) and [Box Alignment](https://www.w3.org/TR/css-align-3/). Columns stack at natural or requested heights. Vertical flex factors, column wrapping, baseline alignment, min-content sizing, full constraint redistribution and absolute, fixed or sticky positioning are outside this experiment. `inline-flex` starts a block-level group. Image size and origin limits still apply.

## Check locally

Follow the [pinned build and font setup](BROWSING.md#reproduce). Rebuild **both** the helper and the window because the document format now includes group boundaries.

```sh
export BEND_LIB="$PWD/build/hub"
bun ../bend/bend2/main.ts experiments/web/Fetch.bend -o build/web/Rede
bun ../bend/bend2/main.ts experiments/web/main.bend -o build/web/Navegador
mkdir -p build/flex
bun ../bend/bend2/main.ts experiments/web/FlexCheck.bend -o build/flex/FlexCheck
build/flex/FlexCheck
bun ../bend/bend2/main.ts experiments/web/StyleBench.bend -o build/flex/Bench
for kind in plain styled linked column; do
  /usr/bin/time -l build/flex/Bench "$kind"
done
```

The captures in `build/flex/` use the browser's own 2× renderer. The narrow capture is a resized macOS view. Android was not tested.

## Checks and measurements

The native tests matched every pixel of a cached scroll and a fresh frame with two links to images and two different text runs sharing a row. The longer variant with 20 paragraphs also passed natively. The longer fixture hit a memory fault under the Bend interpreter on this Mac. The cause there remains open. The packaged helper read Example Domain over HTTPS. A live run through IANA's linked stylesheet, About link, Back and Forward restored scroll and focus.

[Raw measurements](flex-runs.tsv) compare one Mac with [the preceding revision](https://github.com/moganite-apps/WebBrowser/commit/de784258f297192aa98ed49b30b9899c612e0a8c). Launch order alternates within pairs. Times are in whole milliseconds. RSS is peak resident memory per process. Network and decode time are excluded from the paired measurements.

[StyleBench](StyleBench.bend) measures local HTML through layout and first raster, then 16 scroll steps and Back. The plain, embedded and linked cases use identical inputs across versions. The column case adds a flex column around the same 50 items in 0.8. Its 0.7 control uses the embedded block style. No external network request runs during the linked case.

| Page | Pairs | Load + paint (ms) | Scroll median / p95 / max (ms) | Back (ms) | CPU (ms) | RSS (MiB) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Plain | 6 | 21.5 → 21 | 10 / 11 / 12 → 10 / 11 / 12 | 24 → 23 | 735 → 740 | 38.3 → 37.9 |
| Embedded | 6 | 23 → 23 | 10 / 11 / 12 → 10 / 12 / 13 | 24 → 24.5 | 735 → 740 | 38.4 → 38.1 |
| Linked | 18 | 23 → 22 | 9 / 12 / 61 → 9 / 13 / 55 | 23 → 24 | 715 → 710 | 37.9 → 38.2 |
| Block → column | 6 | 23 → 24 | 10 / 16 / 48 → 10 / 11 / 12 | 24 → 24 | 755 → 750 | 37.5 → 37.9 |

Each arrow compares 0.7 with 0.8. Values are medians unless marked otherwise. CPU covers the entire run. The first six linked pairs had scroll p95 of 13 → 18 ms. Adding 12 pairs narrowed that gap to 1 ms. Worst linked load plus paint was 25 → 37 ms. The column cost about 1 ms more up front in this sample. Small samples and variable stalls preclude a speedup claim.

The signed app `smoke` runs open, submit four frames and exit. In six pairs the median process lifetime was 315 → 320 ms, CPU 230 → 220 ms and peak RSS 95.4 → 91.5 MiB. This interval includes shutdown.

### Native window

Eight pairs of [KeyTrace](KEYS.md) `field scroll` runs used the same PNG and JPEG tiles and 120 moves per window. This gallery uses block layout in both versions. The 0.8 test executable also contains the offline checks. The signed app measurements above use the shipping binaries.

| Median unless noted | 0.7 | 0.8 |
| --- | ---: | ---: |
| First frame including window setup | 280 ms | 280.5 ms |
| First simulated address edit | 27 ms | 29 ms |
| Scroll median / p95 / max | 7 / 10 / 31 ms | 7 / 10 / 1,010 ms |
| Draw p95 / max | 8 / 28 ms | 8 / 62 ms |
| Window.frame p95 / max | 2 / 12 ms | 2 / 1,007 ms |
| CPU per process | 2,425 ms | 2,400 ms |
| Peak RSS | 108.2 MiB | 108.4 MiB |

The second move of the second 0.8 run spent 3 ms drawing and 1,007 ms inside `Window.frame`. Four additional pairs did not reproduce that delay. The trace cannot identify the cause inside the runtime or establish whether the window was occluded. Keep this stall and the separate 62 ms draw (pair 3, move 117) open. The unchanged median and p95 do not rule out regressions in slow frames.

In the TSV, order is per scenario. Each window sample groups setup, draw, frame and event checks. The edit adds the preceding gap first. A vertical bar separates moves. App rows store process lifetime in `load_ms`. One interrupted run stopped after the edit and was repeated. Its partial record is separate from complete runs.
