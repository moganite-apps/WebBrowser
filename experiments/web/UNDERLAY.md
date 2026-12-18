# CSS backgrounds behind content

Version 0.18.0 continues [stage 3](../../vision.txt). An image can now share a box with text, underlined links and nested fills. A missing or slow image leaves the text and fallback color visible. Image arrival does not change the line breaks, link rectangles or scroll offset.

## Scope

- [Declarations](Declarations.bend) carries one same-origin URL, its position and size through the cascade. A position takes one or two keywords, lengths or percentages. Version 0.18.0 accepts two dimensions or `auto`. Version 0.19.0 adds [cover and contain](ASPECT.md) and accepts the URL before or after the position and size. A shorthand example is `background: url(map.svg) no-repeat right center / 80px 40px`. A later color-only shorthand clears the picture. A separate `background-color` preserves it.
- [Layout](WebLayout.bend) resolves the size against the padding box at each width. For a [percentage position](https://www.w3.org/TR/css-backgrounds-3/#background-position), multiply the space left after sizing by the percentage. A 320 px box with an 80 px picture at 75% starts the picture at 180 px. Negative offsets and oversized pictures crop the source. An explicit size allows layout to skip a fully clipped image before requesting it.
- [Underlay](Underlay.bend) uses the existing [image cache](IMAGES.md) and the foreground's glyph masks. After copying the visible part of a ready tile, it restores child colors, glyphs and decorations in intersecting regions. Ordinary photos stay in front. For a stable 2× scroll with backgrounds alone, [scroll reuse](Scroll.bend) follows the 16 px text tiles at each edge. A mixed page can still use the existing 128 px photo boundary. Full 16 px squares with a uniform base use the normal glyph renderer. Partial squares mask the individual samples. There is no second viewport bitmap or persistent glyph cache.
- [Empty logos](BACKGROUNDS.md) with fixed pixel dimensions and default geometry retain the compact image representation. Images still share the 12-entry, 262,144-pixel budget. A single image must fit within 496 × 256 and 98,304 logical pixels. An explicit 1 × 1 or fully clipped result is skipped.

There is one painting layer per eligible box. An automatic dimension uses the box extent. Repetition, fixed backgrounds, multi-layer shorthand and general CSS stacking contexts remain open. Inline decoration can form a separate box. Transparent pixels use the resolved solid color, so overlapping transparent pictures can differ from a full browser. The implementation retains the reader's same-origin, format and stylesheet limits.

## Visual checks

[LayerCheck](LayerCheck.bend) compares a solid tile under text to a separate CSS color reference. It also checks link geometry, crop offsets, request limits, responsive positions, bitmap arrival and 50 incremental frames at 1× and 2×. [LayerBench](LayerBench.bend) drives the browser and both packaged workers without opening a window.

The local guide loaded one landscape behind the heading and one compass at `94% center`. The server saw a single request for each. For scrolling, remove the compass image, repeat the article six more times and use an 800 px viewport. The same HTML runs on both builds. A second control compares the same new layout with the 480 × 180 tile absent and present.

Both the saved and live IANA pages matched 0.17.0 byte for byte in PNG captures at 380, 800, 1,000 and 1,001 CSS px. The local server saw one request per logo. The sequence 800 → 1,000 → 1,001 → 380 → 800 retained image revisions 1, 1, 2, 2, 2 and link counts 35, 35, 36, 35, 35. Each run compared 64 incremental frames to full redraws. Hacker News also matched at 800 px, including a separate replay with a linked 18 px foreground icon. These comparisons check consistency with the prior build and full redraws in this engine.

## Local measurements

17 December 2026 on Apple silicon, Bend `48afbdd3`. [Raw measurements](underlay-runs.tsv) include every move. The order alternates within each pair. No window activation, Metal presentation, network latency to live sites or device-level Android measurements are included. All times are in milliseconds and memory in MiB. Values are process medians except for the pooled step p95 and maximum.

The preview and linked CSS helpers use identical HTML and loopback responses. The initial replies are identical to 0.17.0. The IANA styled reply is 8,606 bytes, up from 8,458. Two inner styles enter the shared table before empty boxes collapse to the compact logo row. Hacker News remains at 37,160 bytes. The timing utility reports CPU and wall time in 10 ms increments. A displayed zero means below its reporting precision.

| Helper | Pairs | Wall | CPU | Instructions (millions) | Peak RSS | Peak footprint |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Preview, IANA | 12 | 10 → 10 | 0 → 0 | 70.9 → 71.1 | 4.92 → 4.99 | 2.25 → 2.24 |
| Preview, Hacker News | 12 | 35 → 30 | 30 → 30 | 345.6 → 346.8 | 7.87 → 7.96 | 5.09 → 5.08 |
| Linked CSS, IANA | 16 | 30 → 30 | 30 → 30 | 354.3 → 358.1 | 8.27 → 8.41 | 5.37 → 5.37 |
| Linked CSS, Hacker News | 16 | 70 → 70 | 60 → 60 | 750.7 → 754.6 | 6.36 → 6.56 | 3.49 → 3.53 |

For the renderer comparison, compile the same [LayerBench](LayerBench.bend) against both versions, with default runtime settings. Open measures decoding the saved layout, laying out and drawing the first document frame before adding a bitmap. The 128 movements are four round trips of 16 steps each way at 14 CSS px per step. Total process CPU and peak memory also include font preparation and injecting the saved tile. Separate workers have their own peaks. Do not add them as a simultaneous peak.

| Replay at 800 px | Pairs | Open | 128 moves | Step p95 | Max | CPU | Peak RSS | Peak footprint |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| IANA | 14 | 14 → 14 | 269.5 → 278.5 | 5 → 4 | 16 → 186 | 1120 → 1140 | 18.13 → 18.41 | 15.97 → 16.12 |
| IANA, repeat | 20 | 13 → 13 | 241 → 243 | 3 → 3 | 8 → 10 | 1065 → 1050 | 18.05 → 18.07 | 15.88 → 15.77 |
| Hacker News | 12 | 42 → 43 | 733.5 → 740 | 10 → 11 | 577 → 40 | 2280 → 2335 | 26.64 → 26.48 | 24.88 → 24.64 |
| Guide, 0.17 → 0.18 | 12 | 12.5 → 11 | 317.5 → 416.5 | 4 → 6 | 66 → 16 | 1180 → 1270 | 18.34 → 18.39 | 16.78 → 16.20 |
| Guide, empty → ready cache | 12 | 11 → 11 | 281.5 → 438.5 | 4 → 6 | 13 → 51 | 1065 → 1305 | 17.46 → 18.35 | 15.70 → 16.16 |
| Guide, initial → final composition | 12 | 11 → 11 | 713 → 387 | 8 → 5 | 17 → 24 | 2215 → 1220 | 19.50 → 18.40 | 17.32 → 16.20 |

The last row holds the page and the ready bitmap constant. The initial implementation repainted at photo boundaries. The 16 px text path cut median scroll time by 46%, CPU by 45% and peak RSS by 1.10 MiB in this comparison. All 12 pairs used less CPU and RSS. The change still has a cost against 0.17.0 on the guide, where that version omitted the landscape and grouped the text differently. The median total rose 99 ms over 128 moves (about 0.77 ms per move) and CPU rose 90 ms. The step p95 rose from 4 to 6 ms. The empty-cache control shows what the picture itself adds when layout stays fixed.

IANA had a 186 ms step in the first pass. A repeat with 20 new pairs peaked at 10 ms on 0.18.0. Across both passes two of 4,352 new steps exceeded 16 ms. The paired median changes were +3 ms per 128 moves, zero for opening, −35 ms CPU, +0.125 MiB RSS and −0.008 MiB footprint. The 186 ms pause remains unexplained. Hacker News also showed timing variability, including a 577 ms outlier on the old build. These runs cannot exclude small regressions or rare stalls.

In the TSV, `lyPreview` and `lyWorker` compare the packaged helpers. The early `lyIana`, `lyHN`, `lyDemo` and `lyPaint` series predate the smaller strips and include a period of unusually high wall times. The table uses `edIana`, `edRepeat`, `edHN`, `edDemo`, `edPaint` and `gainDemo` in that order. The last two rows are controls. All other rows compare 0.17.0 with 0.18.0.

## Reproduce without a window

Use the [pinned toolchain and prepared fonts](MEDIA.md#reproduce) and the [background helpers](BACKGROUNDS.md#reproduce). Build the check in the same source tree as the helpers. Run from the project root.

```zsh
unset BENDRTS
mkdir -p build/bg build/layer/site build/svg
for pair in Fetch:Rede PhotoFetch:Imagens LayerCheck:LayerCheck LayerBench:LayerBench; do
  bun --smol ../bend/bend2/main.ts "experiments/web/${pair%:*}.bend" -o "build/bg/${pair#*:}"
done
build/bg/LayerCheck
testbin=build/bg/LayerBench
"$testbin" site https://www.iana.org/
"$testbin" html >build/layer/site/index.html
"$testbin" serra >build/layer/site/serra.svg
"$testbin" rosa >build/layer/site/rosa.svg
```

Serve `build/layer/site` over HTTP on loopback. With a server on port 48391, run `build/bg/LayerBench local http://127.0.0.1:48391/` to write `build/layer/guide.png`. The fixture uses two SVG requests. Compare against the prior release using the [saved-reply procedure](BACKGROUNDS.md#reproduce) and the same prepared fonts. Use `current dump` to check the one-image replay against full redraws before running `current time`. The corresponding `prior` modes leave the cache empty.
