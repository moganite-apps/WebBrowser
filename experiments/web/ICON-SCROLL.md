# Stalls while scrolling past a small image

[The original 111 ms movement](SVG.md#page-replay) came from a saved reply and a predecoded tile. In `sicon`, process 2 with the logo, moves 117 and 118 took 111 and 76 ms. Move 109 in process 11 took 62 ms. The page was 77, 70 and 91 points down, respectively. All three offsets are beyond the logo. With four passes per process and 12 processes, the same direction and position as move 117 occurred 48 times. Its median was 14 ms and p95 was 23 ms. That original recording has no per-stage clocks.

## Is the SVG responsible?

[IconTrace](IconTrace.bend) replays three variants of the same capture. `prior` has no logo or corresponding link. `current` has the real 18 × 18 logo. `flat` uses the current reply, link, dimensions, cache revision and slot, replacing just the decoded icon by its solid background. No network, decoder, window or Metal presentation runs during the replay.

In `tbase` the logo was visible for 168 of 768 moves. The overlay interval took at most 1 ms, including the control that did no overlay work. At the original three positions the logo was always offscreen and every frame reused the overlap. The same steps took 7–23 ms with the logo. The largest stall in these traces occurred **without** an image.

| No-image run 5 | Event | Glyph runs | Overlap check | Region index | Raster | Overlay | Seam and release | Total ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Move 36 | 0 | 19 | 2 | 2 | 51 | 0 | 10 | 84 |
| Move 37 | 0 | 7 | 0 | 1 | 25 | 0 | 30 | 63 |

Across the 2,304 baseline moves, rasterization accounted for 33.8% of measured work, the final seam and release interval 33.8%, and preparing glyph runs 20.6%. The last interval includes the cost of letting go of the previous frame. The trace cannot separate memory management from drawing or time spent off CPU. Similar stalls can happen without an SVG. The exact cause of the original 111 ms sample remains unknown.

## Changes

- [WebPaint](WebPaint.bend) walks the previous visible runs in layout order. It consumes an entry even when its line just left the viewport. A surviving line keeps its masks. Only a newly visible line starts a glyph job and searches nearby labels for reuse. Layout indices stay ordered when table cells share a baseline or appear out of vertical order. Initial preparation stays parallel. Reflow and scale changes still invalidate the previous runs.
- [Scroll](Scroll.bend) subdivides partial text and icon boundaries one more level, down to 64 physical pixels. A 14 px move back up puts the start of the safe band at 134 px. Previously that repainted through row 255. Now rows 192–255 can come from the previous frame. The row entirely covered by the toolbar can be skipped. The gallery still clips to its original 128 px boundaries. No extra frame, glyph cache or image is retained.

In the six rotating `t3` trials on the page with the logo, the original, smaller boundaries alone and both changes gave medians of 16, 16 and 13 ms. Median process peak RSS was 28.38, 27.38 and 24.96 MiB. The combined version used less CPU, less peak memory and less total scroll time in every pair. This driver excludes the first paint of the placeholder. The comparison below includes it.

## Matched builds, 0.11.0 → 0.11.1

macOS, 16 December 2026, Bend 48afbdd3. Each pair alternates its starting version by round. Each process runs 128 moves at 800 × 560 points, 2×, reversing every 16 moves. Unless specified, each step is 14 physical pixels. Medians and nearest-rank p95 and p99 pool movements by input and build. Process totals, CPU across threads and peak RSS are medians across processes. Times resolve 1 ms inside the replay and 10 ms for process CPU and wall time. The compilers were idle.

| Page and displacement | Pairs | Scroll p50 / p95 / p99 / max (ms) | >16 ms | Total scroll (ms) | CPU (ms) | Peak RSS (MiB) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| News, logo | 16 | 7 / 13 / 18 / 34 → 5 / 9 / 12 / 24 | 35 → 3 | 843 → 595 | 4380 → 2635 | 30.04 → 26.99 |
| News, no logo | 10 | 7 / 13 / 16 / 21 → 5 / 9 / 12 / 16 | 11 → 0 | 854 → 606 | 4425 → 2705 | 29.63 → 26.91 |
| PNG and JPEG | 10 | 4 / 7 / 9 / 14 → 3 / 7 / 9 / 12 | 0 → 0 | 447 → 404.5 | 2075 → 1705 | 22.55 → 21.75 |
| Four repeated pairs | 10 | 3 / 6 / 8 / 10 → 3 / 5 / 7 / 9 | 0 → 0 | 361 → 341 | 1535 → 1290 | 21.80 → 20.28 |
| Paragraphs, 14 px | 16 | 3 / 5 / 7 / 12 → 3 / 5 / 8 / 25 | 0 → 2 | 398 → 335 | 1855 → 1440 | 22.38 → 20.53 |
| Paragraphs, 16 px | 6 | 5 / 6 / 7 / 9 → 4 / 6 / 7 / 12 | 0 → 0 | 602.5 → 568 | 3195 → 2745 | 22.98 → 21.04 |
| Paragraphs, 128 px | 16 | 4 / 8 / 10 / 16 → 4 / 7 / 8 / 14 | 0 → 0 | 469.5 → 463.5 | 2065 → 2075 | 23.66 → 22.34 |

- Each build rendered 10,752 movements in 84 processes. All 84 pairs used less peak RSS in the new build. On the page with the logo, median peak RSS fell by 3.05 MiB. Process CPU fell by 40%, retired instructions by 27% and scroll time by 29%. Every one of the 16 logo pairs improved on all four measures. Removing the logo also gave a 29% drop in scroll time.
- The original 111 ms stall did not recur in either matched build. The maximum at step 117 was 21 → 12 ms. The three new moves over 16 ms on the logo page were consecutive at the end of round 9. The trace cannot rule out a future spike.
- Through first raster, the logo page initially measured 38.5 → 39.5 ms. Six additional pairs (`tnews`) measured 38.5 → 38 ms. The combined median was 38.5 → 38 ms. The page without the logo stayed at 38 ms. The two gallery cases measured 32 → 32 ms and 31.5 → 32 ms. These clocks start after font preparation and omit native launch, network, image decoding and presentation.
- The first six 128 px paragraph pairs measured 5 → 6 ms, then 4 → 4 ms in ten more (`tcheck`). The combined CPU median rose by 10 ms per process. At 14 px, two new paragraph moves took 21 and 25 ms in the same run. Both builds stayed within 12 ms in the repeat. The table includes every run.
- In the separate instrumented series, glyph preparation fell from 20.6% to 5.7% of measured time. On the new logo trace the maximum was 35 ms. The instrumented sets ran at different times and had 278 → 322 moves above 16 ms across all three inputs. Use the interleaved production runs above to compare speed.

## Pixel checks

The two news captures matched the previous PNGs byte for byte. The independent redraw checks covered 82 SVG movements plus arrival, 64 news movements, 197 text and table movements, and 233 gallery comparisons including the arrival of a bitmap during scrolling. The probe also compared 32 positions per input with independent draws. These tests include the toolbar, repeated labels, cropped edges, odd window sizes, scale changes between fixtures and 1× fallback.

## How to repeat

Use the [0.11.0 build setup](BROWSING.md#reproduce) and the [saved inputs for SVG and gallery replay](SVG.md#checks-and-reproduction). Keep the same replies, fonts, logo and photo tiles for all pairs. The web page changes over time. Run from the checkout root. The phase probe also builds against [f37426f](https://github.com/moganite-apps/WebBrowser/commit/f37426f) by copying only `IconTrace.bend` there.

```sh
mkdir -p build/svg
for src in IconTrace SvgReplay ScrollCheck PhotoScrollCheck ScrollBench; do
  bun ../bend/bend2/main.ts "experiments/web/$src.bend" -o "build/svg/$src"
done
for page in prior flat current; do
  build/svg/IconTrace "$page" check
  build/svg/IconTrace "$page" trace
  /usr/bin/time -l build/svg/IconTrace "$page" time
done
build/svg/SvgReplay check
for page in prior current; do
  build/svg/SvgReplay "$page" dump
  /usr/bin/time -l build/svg/SvgReplay "$page" time
done
for kind in gallery dense; do
  /usr/bin/time -l build/svg/SvgReplay "$kind" scroll
done
build/svg/ScrollCheck
build/svg/PhotoScrollCheck
build/svg/PhotoScrollCheck captured
for kind in unaligned small large; do
  /usr/bin/time -l build/svg/ScrollBench "$kind" reuse
done
```

[Phase records](icon-phases.tsv) preserve the order of the three inputs in each round. `tbase` and `tafter` use the same probe before and after the changes. Each line gives the logical offset, whether the slot is visible, whether reuse was safe and the consecutive millisecond intervals. The gap includes logging and is excluded from phase totals. The trace splits the fixed 2× path. Its check mode additionally compares every visible pixel with a fresh independent draw. Time mode calls the production scroll path directly. A reference raster never runs in a timed process.

[Process records](icon-scroll-runs.tsv) include the original order and all outliers. `t3` uses the same trace executable source in time mode for the baseline, smaller boundary cells alone, and both changes. In `tpaired` and `tnews` the [SvgReplay](SvgReplay.bend) driver measures the two news replies and both galleries. `ttext` and `tcheck` call [ScrollBench](ScrollBench.bend) from the same combined gallery and paragraph test driver on both sides. The older paragraph binary predates SVG. Its image-free traversal is unchanged from 0.11.0. Comparing the two news replies directly would mix two layouts, so the production comparisons always match each reply against itself.
