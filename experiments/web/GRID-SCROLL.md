# Grid scroll cost on macOS

On the same 72-link Grid page, median peak RSS fell from 21.46 to 20.45 MiB and the median time for 128 movements from 283.5 to 241 ms. The first draw still completed in 12 ms including load. The [original experiment](GRID.md#isolating-the-layout) compared two layouts in one build. The direct comparison below holds the layout fixed and changes the renderer.

## Revisiting the five slow movements

In the original `gridonly` data, all five movements over 16 ms occurred on the last return to the top. They were moves 116 in round 13, 116–117 in round 23 and 122–123 in round 30. The three processes had the same page fault count (two) as the other 29 Grid processes. Their peak RSS, instruction counts and involuntary context switches were all inside the ranges of the other runs. Those counters cover whole processes. They cannot identify the cause of an individual pause.

We repeated the 32 alternating Flexbox → Grid pairs on the original executable and on the new one. Both versions rendered the same initial pixels across layouts.

| Same binary, Flexbox → Grid | Peak RSS (MiB) | p50 / p95 / p99 / max (ms) | >16 ms per 4,096 moves |
| --- | ---: | ---: | ---: |
| Original 0.12.0 (`gridonly`) | 21.64 → 21.85 | 3 / 5 / 6 / 10 → 3 / 5 / 7 / 28 | 0 → 5 |
| Repeat 0.12.0 (`g0repeat`) | 21.47 → 21.43 | 3 / 4 / 5 / 43 → 3 / 4 / 5 / 16 | 1 → 0 |
| 0.12.1 (`g2match`) | 20.61 → 20.70 | 2 / 4 / 5 / 19 → 2 / 4 / 7 / 27 | 3 → 1 |

The original +0.21 MiB difference changed sign on repeat. The five pauses also failed to recur on the original build. One 27 ms Grid movement remained in the new sample (round 21, move 93). The three slow Flexbox movements all came on the last return in round 19.

There is a repeatable cost on later trips. On the unchanged executable the median time for each 16-move return grew from 37 to 47, 54 and 59 ms on Grid and from 38 to 47, 53 and 58 ms on Flexbox. Both layouts reuse their existing geometry. This pointed to shared scroll work.

## What changed

- [Regions](Regions.bend) drops text spans and boxes wholly inside the reused band once, before the exposed cells query the paint list. [Scroll](Scroll.bend) rounds the band inward to whole 64 px cells. It keeps the 4 px glyph masks, box margins, clipping order and partial cells at the edges. The filter runs only on a safe wheel overlap with text or one small icon.
- When an offset cuts across two solid squares, identical colors collapse immediately. Different colors share the exact horizontal split between both columns. Mixed squares still descend to the required pixels. This also works on gallery tiles. No new cache, scaling or scroll rounding is involved.

In separate trials the filter alone (`g1test`, ten Grid pairs) took median CPU from 1,350 to 1,040 ms and peak RSS from 21.43 to 20.58 MiB. Adding the solid split (`g2test`, twelve pairs) took CPU from 1,030 to 1,000 ms and RSS from 20.64 to 20.55 MiB. That second trial includes a 52 ms movement on the new build (round 5, move 94). The two trials ran at different times. Use the direct comparison for the combined effect.

## Same page, different renderer

Apple silicon, macOS, 16 December 2026, Bend `48afbdd3`. Each `gfinal` row compares 0.12.0 → 0.12.1 in 16 alternating pairs, reversing fixture order each round. Each process performs four round trips on a 1600 × 1120 surface at 2×. A wheel delta of 14 moves the document by seven logical units, or 14 physical pixels. Percentiles pool 2,048 movements per input and build. The other figures are process medians. CPU includes user and system time. Through first draw includes local input handling and paint as described in [Grid](GRID.md#windowless-measurements). These windowless replays exclude network, app launch and Metal presentation.

| Page | Pairs | Scroll p50 / p95 / p99 / max (ms) | >16 ms | Total scroll (ms) | CPU (ms) | Peak RSS (MiB) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Grid, 72 links | 16 | 2 / 3 / 4 / 24 → 2 / 3 / 3 / 13 | 1 → 0 | 283.5 → 241 | 1340 → 990 | 21.46 → 20.45 |
| News, logo | 16 | 3 / 4 / 4 / 8 → 2 / 3 / 4 / 6 | 0 → 0 | 375.5 → 310.5 | 1850 → 1300 | 26.56 → 26.75 |
| PNG and JPEG | 16 | 2 / 3 / 3 / 3 → 2 / 3 / 3 / 6 | 0 → 0 | 221.5 → 223 | 985 → 1000 | 21.66 → 21.73 |
| Flex, 72 links | 16 | 2 / 3 / 4 / 6 → 2 / 3 / 3 / 5 | 0 → 0 | 289 → 242 | 1350 → 990 | 21.50 → 20.55 |
| News, no logo | 16 | 3 / 4 / 4 / 5 → 2 / 3 / 4 / 5 | 0 → 0 | 375.5 → 311 | 1845 → 1300 | 26.56 → 26.73 |
| Four repeated pairs | 16 | 1 / 2 / 2 / 3 → 1 / 2 / 2 / 10 | 0 → 0 | 185 → 185.5 | 750 → 750 | 20.70 → 20.49 |

| Input | Through first draw (ms) | First draw (ms) | Instructions per process (M) |
| --- | ---: | ---: | ---: |
| Grid, 72 links | 12 → 12 | 6 → 6 | 11911 → 9871 |
| News, logo | 22 → 22 | 12 → 12 | 14801 → 12720 |
| PNG and JPEG | 16 → 16 | 3 → 3 | 9270 → 9105 |
| Flex, 72 links | 12 → 12 | 6 → 6 | 11910 → 9863 |
| News, no logo | 22 → 22 | 12 → 12 | 14825 → 12729 |
| Four repeated pairs | 16 → 16 | 2 → 3 | 6615 → 6440 |

Grid used less peak memory and CPU in every pair and scrolled faster in 15 of 16 pairs. The median cost of the last return fell from 43.5 to 36.5 ms. Later trips still cost more than the first (26 ms in the new build). Median news RSS rose by 0.19 MiB with the logo and 0.17 MiB without it. The two-photo gallery used 0.07 MiB more and took 1.5 ms longer across 128 moves. The harness retained all outliers.

## Where the cost appears

[GridProbe](GridProbe.bend) starts a fresh process for each stop. The table shows median peak RSS in MiB across ten Flexbox → Grid pairs at each stop. These are cumulative high-water marks. Subtracting the rows cannot measure retained layout objects. Layout alone showed a difference of at most 0.016 MiB in these medians. Most of the increase within each build came after drawing began.

| Stop | 0.12.0 (`g0stage`) | 0.12.1 (`g2stage`) |
| --- | ---: | ---: |
| Decoded document | 5.203 → 5.203 | 5.156 → 5.156 |
| Layout | 5.484 → 5.500 | 5.453 → 5.453 |
| First paint | 15.133 → 15.141 | 15.039 → 15.180 |
| 32 movements | 20.172 → 20.258 | 20.063 → 20.086 |
| 96 movements | 21.281 → 21.336 | 20.625 → 20.656 |
| 128 movements | 21.672 → 21.680 | 20.867 → 20.852 |

On the separate baseline probe, round 3 of the 128-movement Grid run hit 19 and 18 ms at moves 112 and 116. The new 96-movement probe hit 20 ms at move 78 in round 4. The timing probes still see occasional pauses.

[IconTrace](IconTrace.bend) splits 12 more pairs per build into phases. Every traced move passed the overlap guard, had no visible images and stayed at or below 16 ms. The totals below cover 1,536 Grid movements per build in integer milliseconds. Raster includes filtering and reusing the prior pixels. The final interval combines toolbar composition and releasing the old frame. These runs were taken separately, so use their breakdown to locate work and the paired runs above to estimate the change.

| Trace | Gap | Event | Runs | Guard | Index | Raster | Overlay | Seam and release |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `g0trace` | 11 | 14 | 146 | 30 | 314 | 1,952 | 3 | 1,856 |
| `g2trace` | 5 | 9 | 131 | 26 | 209 | 1,168 | 0 | 1,380 |

Raster and the final interval accounted for 88% of the baseline total. Across the 12 first and last returns (192 movements each), the final interval grew from 169 to 321 ms on the baseline, and from 130 to 212 ms after the change. This is the largest remaining source of growth. The probe cannot separate deallocation, composition and time off CPU inside that interval. The [frame release experiment](FRAME-RELEASE.md) measures the cost of dropping the previous image separately and compares 16 consecutive round trips.

## Reproduce offline

Use the [compiler and local inputs](GRID.md#reproduce-without-opening-a-window). Compile the unchanged [GridBench](GridBench.bend) on each revision. Copy only the new GridProbe file to the baseline (`3235172`) for the staged and traced runs. From the project root, after preparing fonts and tiles, run the following on the new build.

```sh
export BEND_LIB="$PWD/build/hub"
for entry in GridBench GridProbe EdgeSuite; do
  bun ../bend/bend2/main.ts "experiments/web/$entry.bend" -o "build/svg/$entry"
done
build/svg/EdgeSuite
for layout in grid flex; do
  build/svg/GridProbe "$layout" check
  build/svg/GridBench "$layout" cards dump
  /usr/bin/time -l build/svg/GridBench "$layout" cards time
  for stop in decode layout first once three four trace; do
    /usr/bin/time -l build/svg/GridProbe "$layout" "$stop"
  done
done
cmp build/svg/grid-bench.png build/svg/flex-bench.png
```

Both layouts matched independent full redraws at every visible pixel across all 256 scroll frames. Initial captures matched 0.12.0 byte for byte, including four responsive samples and the news controls. [EdgeSuite](EdgeSuite.bend) checks all 63 offsets inside a 64 px cell, partial masks, 1× and 2× paths, mixed input, links, tables, SVG and captured PNG/JPEG images. Keep captures and reference draws outside timing runs.

The [process records](grid-scroll-runs.tsv) preserve execution order, OS counters and every movement. The [phase records](grid-scroll-phases.tsv) keep each traced step. For `g0repeat` and `g2match`, old/new mean Flexbox/Grid within one executable. For `g1test`, `g2test` and `gfinal`, old/new refer to the builds compared above and `cards` always means Grid. In the stage series the build column holds the layout and the fixture column identifies the stop. For controls, run GridBench with `current time`, `prior time`, `gallery scroll` or `dense scroll`.
