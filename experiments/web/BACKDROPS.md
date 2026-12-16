# Sharing horizontal backgrounds in 0.15.1

**Keep horizontal reuse in the page renderer.** In 26 paired IANA replays with the same CSS colors, median scroll time fell from 310.5 to 297.5 ms (4.2%) and process CPU from 1,160 to 1,130 ms (2.6%). Elapsed time fell in 23 pairs, CPU fell in 23 and both fell together in 22. Median peak RSS fell from 20.09 to 19.89 MiB and peak physical footprint from 17.92 to 17.76 MiB. Median open held at 15 ms, p95 at 4 ms per step and the slowest step went from 9 to 7 ms. These combine `rowTrial` and `rowPages`, with every step retained.

The colored page still takes work. In the 16 four-way rounds, scroll time went from 290.5 ms on the original renderer and old palette to 311.5 ms on the original renderer and theme. The new renderer measured 290 ms and 297.5 ms respectively. The remaining theme cost was 7.5 ms over 128 moves. Its median peak RSS was 19.89 MiB versus 19.80 MiB for the original plain page. Small differences between process peaks vary across runs.

The [previous experiment](VARIABLES.md) showed a 3–5% scroll cost and about 0.10 MiB extra peak RSS on IANA when its CSS colors became visible. The question is how much work those pixels require after the network helper has finished.

## Where the time goes

[BackdropFixture](BackdropFixture.bend) changes only the foreground and background fields of the saved IANA reply. The unchanged theme round-trips byte for byte. The flat control has all 14 style entries and renders the same initial PNG as the earlier 11-entry reply. All five have 36 links. This diagnostic is specific to this capture's palette.

Ten rotations of one 0.15.0 executable (`inkStudy`) gave these medians. Each run opens a fresh process and scrolls 128 times at 2×. The step percentiles pool all steps. CPU includes user and system time for the entire process. RSS and physical footprint are separate process peaks.

| Reply | Open ms | Scroll ms | CPU ms | Instructions (B) | RSS MiB | Footprint MiB | p95 ms | Max ms | >16 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 0.14.1 reply | 15 | 293 | 1070 | 5.83 | 19.79 | 17.63 | 4 | 5 | 0 |
| Old palette, new styles | 15 | 292.5 | 1070 | 5.83 | 19.84 | 17.69 | 4 | 5 | 0 |
| Text only | 15 | 291 | 1065 | 5.85 | 20.04 | 17.88 | 4 | 5 | 0 |
| Background only | 15 | 311 | 1140 | 6.24 | 19.96 | 17.79 | 4 | 5 | 0 |
| 0.15.0 reply | 15 | 314 | 1140 | 6.24 | 19.95 | 17.78 | 4 | 5 | 0 |

Adding the gray background increased elapsed time, CPU and instructions in **every** round with either text palette. It added about 400 million instructions per process. The new text colors and style entries had little effect on scroll time.

## Peak memory

The default worker pool varies by several memory pages between processes. On one worker (`inkSolo`, six rotations), median peak physical footprint was 9.27 MiB for the old, flat and ink replies. Both gray-background cases reached 9.52 MiB. The ink → theme difference was positive in all six pairs. These are process peaks. They separate the cost of painting the background from the style list, but cannot identify individual allocations or predict memory on a phone. With horizontal reuse in both page draw and scroll (`rowSolo`, eight rotations), the themed reply fell from 9.52 to 9.26 MiB and the old palette from 9.27 to 9.13 MiB. All eight themed comparisons saved memory. The remaining difference between palettes was 0.13 MiB. The worker setting is diagnostic only.

## Alternatives

- `bandTrial` reused horizontal samples only on exposed tiles. At default settings, median CPU fell from 1,285 to 1,220 ms over 12 rounds. The earlier palette had one 52 ms step on that prototype. With one worker (`bandSolo`) the theme's peak footprint stayed at 9.53 MiB.
- `clipTrial` let opaque fills continue behind the toolbar before compositing its pixels. Across 16 rounds the median on IANA fell from 339.5 to 320 ms and CPU fell from 1,265 to 1,210 ms. With one worker (`clipSolo`) the peak footprint stayed at 9.52 MiB. `clipPages` includes its controls. This changes what is drawn under the toolbar and leaves the initial draw untouched.

## Reuse within a tile

[View](View.bend) uses the same primitive filter, pixel centers, color conversion and alpha blending as Draw. Once filtered, a tile with exactly one square-cornered box across its full width has identical coverage in every column. The signed distance from both outermost sample centers to the nearest vertical side must be at least half a pixel inside. The background can vary vertically. Draw computes eight 2 × 2 samples instead of 64. Both halves reference the same horizontal strip and identical solid children collapse to one leaf.

The initial 2× draw and [exposed scroll tiles](Scroll.bend) use the same rule. Partial side coverage, rounded corners, glyphs and multi-layer tiles go through Draw's ordinary rasterizer. No page cache, thread setting, wheel distance or image quality setting changes.

[ScrollCheck](ScrollCheck.bend) compares all 256 pixels of 395 tiles with the original renderer, including fractional edges, transparency, gradient backdrops, masks and overlapping boxes. The saved-site checks cover 32 steps in each of the five IANA controls. IANA and Hacker News screenshots matched 0.15.0 byte for byte at 380, 560 and 800 px. The IANA theme and literal CSS matched in pixels, destinations and hit regions at eight resize steps. The full suite also exercises 1× and 2× address edits, keyboard selection, Grid, Flexbox, tables, SVG and photos.

### Address edits

The old [KeyCheck](KeyCheck.bend) counted the entire page after editing a startup frame, then compared it with a redraw using the other renderer. Compressing untouched page tiles made that comparison fail even when the toolbar was excluded. The original build measured 157,444 leaves before and 148,135 after 37 letters. The new build reproduced those exact counts on the startup path. The compact path measured 147,784 and 138,475. Both save 9,309 leaves. The test now requires a strict reduction for **each** renderer and compares every edited pixel against both. Leaf counts describe image structure, separate from peak bytes.

## Other pages and slow frames

Ten pairs per case (`rowPages`), old → new. Times are in ms. Open includes the first render. Prepare is the separate responsive setup when present. Total covers the actions only. RSS and footprint are in MiB.

| Fixture | Open | Prepare | Total | p95 | Max | CPU | RSS | Footprint |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| IANA | 15 → 15 | — | 309.5 → 298.5 | 4 → 4 | 9 → 7 | 1165 → 1140 | 20.09 → 19.93 | 17.91 → 17.79 |
| Hacker News | 36.5 → 36 | — | 486.5 → 480.5 | 5 → 5 | 9 → 6 | 1800 → 1775 | 26.97 → 26.92 | 24.76 → 24.74 |
| Grid | 20 → 20 | — | 376.5 → 361.5 | 4 → 4 | 5 → 5 | 1370 → 1290 | 20.78 → 20.78 | 17.93 → 17.94 |
| Gallery | 31.5 → 31 | — | 366 → 353 | 4 → 4 | 6 → 5 | 1455 → 1420 | 22.05 → 22.13 | 19.29 → 19.37 |
| News and SVG | 37 → 37.5 | — | 491 → 488 | 5 → 5 | 7 → 7 | 1805 → 1795 | 27 → 26.91 | 24.73 → 24.64 |
| 72 links, same literals | 20 → 20 | 24 → 24 | 384 → 371.5 | 4 → 4 | 5 → 45 | 1455 → 1390 | 22.34 → 22.38 | 19.46 → 19.53 |
| Four resizes | 27 → 27 | — | 52.5 → 52 | 16 → 16 | 17 → 21 | 280 → 280 | 19.45 → 19.68 | 16.81 → 17.04 |

The 45 ms step on the 72-link page did not recur in 12 additional pairs (`rowRepeat`, maximum 5 ms on both builds). Across all 22 resize pairs, total time, CPU and RSS matched at 52 ms, 280 ms and 19.47 MiB. The slowest resize was 17 → 21 ms.

In the gallery, all five steps above 16 ms occurred in one candidate process in `rowRepeat`, peaking at 69 ms. Another 20 pairs (`rowGallery`) peaked at 6 → 13 ms. Over all 42 gallery pairs, median total was 363 → 353 ms and CPU was 1,420 → 1,385 ms. p95 held at 4 ms, p99 went from 5 to 6 ms and 0 → 5 of 5,376 steps exceeded 16 ms. The 45 and 69 ms peaks both occurred on step 81, the first reversal of the third trip. On the repeats of each affected fixture following its spike that step stayed at or below 4 ms. The cause remains open.

In 12 typing pairs per input (`rowTyping`), median CPU stayed at 90 ms for 37 letters, 100 ms for the URL and 370 ms for the long URL. The first event plus draw took 0–1 ms at this clock resolution. Total typing medians were 28 → 28, 37 → 37 and 188 → 187 ms respectively. The slowest key went from 5 to 6 ms.

## Reproduce without a window

Use the pinned Bend toolchain and [saved-reply procedure](VARIABLES.md#reproduce) with identical fonts and captures. Compile [VariableBench](VariableBench.bend) at `dc5474e` and at this revision. Each working directory needs the same `build/reader/` and one reply at `build/svg/prior.reply`. Use the same local HTML, CSS and image fixtures. The captures stay local.

```zsh
unset BENDRTS
for entry in BackdropFixture RegionCheck KeyCheck CoverageCheck EdgeSuite VariableCheck VariableBench TypingTrace; do
  bun --smol ../bend/bend2/main.ts "experiments/web/$entry.bend" -o "build/svg/$entry"
done
build/svg/RegionCheck
build/svg/KeyCheck
build/svg/CoverageCheck
build/svg/EdgeSuite
build/svg/VariableCheck
for palette in flat ink paper theme; do
  build/svg/BackdropFixture "$palette" < iana.reply > "build/svg/$palette.reply"
done
cmp iana.reply build/svg/theme.reply
build/svg/VariableBench prior dump
/usr/bin/time -l build/svg/VariableBench prior time
/usr/bin/time -l build/svg/VariableBench +RTS --threads 1 -RTS prior time
```

[Raw measurements](backdrop-runs.tsv) list every process in launch order within its series, including slow steps. The trial series rotate through `legacy` (original renderer and old palette), `before` (original renderer and theme), `after` (candidate and theme) and `plain` (candidate and old palette). The series ending in `Solo` use one worker. For `clipPages`, `rowPages` and `rowRepeat` alternate builds within pairs and rotate pages. Use `prior time` for IANA and Hacker News, `current time` for news with the SVG icon, `grid cards time`, `gallery scroll`, `width settled time` and `resize media short` for the other cases. Only the last case has four steps. The separate `rowTyping` runs use `TypingTrace letters`, `url` and `long` with one step per character including the event and its draw. The IANA replay sends 16 wheel events of 14 px in each direction, four times. These are offline CPU draws. For saved pages, opening covers reply decoding, layout and the initial draw. Network, window creation and Metal presentation are outside the timing.
