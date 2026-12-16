# Releasing scroll frames

The narrow-edge renderer is the default in 0.12.2. It reduced CPU and peak memory on sustained Grid replays while keeping the same visible pixels. The [follow-up on the 59 and 75 ms movements](SCROLL-TAIL.md) separates the phases of new stalls and tests changes to how the renderer schedules work. Across 24,576 steps per build, 11 exceeded 16 ms after the change, up from seven.

The [Grid measurements](GRID-SCROLL.md#where-the-cost-appears) put two operations in the same bucket. Compositing the toolbar also consumed the last reference to the old image. To separate them, [ReleaseProbe](ReleaseProbe.bend) runs the same wheel events with two lifetimes. In normal mode the old image expires at its last use. In held mode an extra reference survives past the seam timestamp. A checked read of its root consumes it before the next timestamp. No work is deferred to the next event. The extra reference changes ownership, so use the held trace for attribution and uninstrumented replays for performance.

## Baseline on 0.12.1

Ten alternating runs per layout and mode, with 128 steps each. The table sums host milliseconds over 1,280 steps per row. The last two columns cover the 160 steps on the first and last returns to the top.

| Layout | Lifetime | Seam | After seam | First return, seam + release | Last return, seam + release |
| --- | --- | ---: | ---: | ---: | ---: |
| Grid | Normal | 1,142 | 0 | 110 | 179 |
| Grid | Held | 94 | 1,019 | 111 | 171 |
| Flexbox | Normal | 1,088 | 1 | 116 | 163 |
| Flexbox | Held | 89 | 1,030 | 108 | 179 |

In held Grid runs, the seam took 10 ms on the first return and 9 ms on the fourth. Releasing the old image grew from 101 to 162 ms. It accounted for 91.6% of the combined time across all movements. These wall-clock intervals include scheduling. They cannot distinguish cache locality from reference-count traffic or explain any individual stall.

A separate tree walk counted every non-leaf position, including shared subtrees each time they appeared. The same 32 counts repeated exactly across the four trips on Grid. The image had 79,066 non-leaf positions at each return to the top. This rules out a growing tree shape for this fixture. Distinct allocations and retained bytes require separate measurements.

## Finding a change worth keeping

Each row compares a prototype with 0.12.1 on the same Grid fixture. Each series had its own control. Cross-series differences include changes in the load on the machine. The [process log](release-runs.tsv) also records the Flexbox and news controls, including all slow steps.

| Prototype | Pairs | 128 moves (ms) | CPU (ms) | Peak RSS (MiB) |
| --- | ---: | ---: | ---: | ---: |
| Parallel seam | 8 | 245 → 204 | 990 → 1350 | 20.77 → 21.11 |
| Local source pairs | 8 | 241 → 181 | 985 → 1150 | 20.67 → 20.24 |
| Smaller interior jobs | 8 | 303 → 208 | 865 → 990 | 21.04 → 20.98 |
| Local pairs with shared cuts | 8 | 238 → 178.5 | 1030 → 1170 | 20.73 → 20.21 |
| Narrow edges with shared cuts | 8 | 266 → 239 | 1145 → 1000 | 20.57 → 20.44 |
| Local pairs with both changes | 10 | 225 → 171.5 | 945 → 1000 | 20.78 → 19.61 |

- `splitTrial` handed old quadrants to independent composition jobs. The extra CPU cost outweighed the shorter elapsed time.
- `regionTrial` detached the toolbar and passed neighbouring squares down the tree during painting. `balanceTrial` split interior jobs to at most 128 px. Both used more Grid CPU.
- `quarterTrial` split the middle source square only once when two output squares needed its halves. This reduced the instruction count but still cost additional CPU.
- `borderTrial` kept the original ownership order and combined the shared cuts with 16 px boundary tiles. `comboTrial` used the same cuts and tiles with local source pairs. The latter had one 37 ms Grid movement. These were the two candidates for a longer test.

## Sustained scroll

The `releaseLong` series rotates all six build orders twice, one process per version in each of 12 rounds. Each run scrolls through 16 round trips on the Grid fixture. Columns show medians, except pooled movement percentiles and counts. Each row includes 6,144 movements.

| Version | 512 moves (ms) | CPU (ms) | Peak RSS (MiB) | p50 / p95 / p99 / max (ms) | >16 ms | First / fourth / last return (ms) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 0.12.1 (old) | 1187 | 4460 | 21.43 | 2 / 4 / 8 / 47 | 3 | 26 / 34.5 / 41.5 |
| Narrow edges (new) | 1094.5 | 4030 | 21.11 | 2 / 3 / 5 / 75 | 5 | 24 / 33 / 34.5 |
| Plus local pairs (local) | 767 | 4260 | 22.41 | 1 / 2 / 4 / 31 | 1 | 21 / 26.5 / 23.5 |

The local-pair prototype saved the most elapsed time but exceeded the previous build's peak memory in all 12 long comparisons. That reversed the short-run memory result. The selected version used less CPU in all 12 long comparisons and had a lower peak in 11. Its 75 ms step occurred in round 3, movement 30.

Two direct repeats kept the same 512-movement input and alternated the first executable. Each row compares 0.12.1 → 0.12.2.

| Series | Pairs | Scroll p50 / p95 / p99 / max (ms) | >16 ms | Total scroll (ms) | CPU (ms) | Peak RSS (MiB) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `releaseTail` | 12 | 3 / 4 / 7 / 30 → 2 / 4 / 8 / 59 | 2 → 4 | 1354 → 1287.5 | 4800 → 4425 | 21.31 → 20.95 |
| `releaseConfirm` | 24 | 2 / 4 / 5 / 25 → 2 / 3 / 4 / 19 | 2 → 2 | 1250.5 → 1084.5 | 4770 → 4160 | 21.31 → 21.11 |

The first repeat had another slow step (59 ms, round 4, movement 403). In the second repeat the new maximum was 19 ms. Pooling all 48 long pairs, including both production builds in the three-way test, gives the following results.

| Grid, 512 movements | 0.12.1 | 0.12.2 | Pairs improved |
| --- | ---: | ---: | ---: |
| Median elapsed scroll (ms) | 1,238.5 | 1,157.5 | 40/48 |
| Median CPU (ms) | 4,655 | 4,160 | 45/48 |
| Median peak RSS (MiB) | 21.33 | 21.09 | 41/48 |
| p50 / p95 / p99 / p99.9 (ms) | 2 / 4 / 6 / 13 | 2 / 4 / 6 / 14 | — |
| Movements >16 ms | 7 | 11 | — |
| Movements >50 ms | 0 | 2 | — |

The two movements over 50 ms occurred in different processes and at different scroll positions. The uninstrumented runs cannot identify which phase stalled. Investigate those rare events separately before attributing them to the old image or to scheduling.

## Paired measurement of the last reference

The fixed 0.12.1 and selected renderers use the same [probe](ReleaseProbe.bend). The `pinPairs` series alternates build order and the two lifetime modes every round. Every row contains 24 Grid processes, or 3,072 movements. Each number is the median sum for one process, in ms. Columns are independent medians.

| Version | Lifetime | Preparation | Paint | Seam | Consume | Whole replay |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| 0.12.1 | Normal | 14 | 135.5 | 125 | 0 | 278.5 |
| 0.12.2 | Normal | 14.5 | 121.5 | 113 | 0 | 255 |
| 0.12.1 | Held | 14 | 145 | 12 | 118.5 | 283.5 |
| 0.12.2 | Held | 14.5 | 110.5 | 11.5 | 100.5 | 230.5 |

Releasing the held reference took less time in 15 of 24 pairs. The difference between the two medians was 18 ms. The median of the paired savings was 8 ms. Total held release time fell from 3,064 to 2,820 ms. The candidate had a 51 ms release in round 21, step 76. In normal mode the combined interval improved in 12 pairs, tied in two and regressed in ten. The median paired saving there was only 1 ms. The full improvement cannot be attributed to release alone.

The earlier unpaired ten-run samples (`pin0` and `pin5`) gave 1,019 and 1,044 ms of held Grid release time respectively. The separate local-pair prototype (`pin6`) reduced the normal seam interval to 103 ms across those ten runs by moving most of the release into paint. Its longer-run memory cost ruled it out. Treat exact reductions as workload dependent.

## End-to-end replay

macOS on Apple silicon, Bend `48afbdd3`, 16 December 2026. Each row in `releasePairs` compares 0.12.1 → 0.12.2 on the same input in 16 alternating pairs. Build order and fixture order reverse each round. Fresh processes perform four round trips of 14 physical px per movement at 2×. The percentiles pool 2,048 steps per build and input. Other columns use process medians. Through first draw includes [local input processing](GRID.md#windowless-measurements). All tests ran without a visible window, network, native startup or Metal presentation.

| Page | Pairs | Scroll p50 / p95 / p99 / max (ms) | >16 ms | Total scroll (ms) | CPU (ms) | Peak RSS (MiB) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Grid, 72 links | 16 | 2 / 3 / 4 / 10 → 2 / 4 / 6 / 11 | 0 → 0 | 279.5 → 256.5 | 1210 → 1100 | 20.84 → 20.61 |
| News, logo | 16 | 3 / 6 / 8 / 27 → 3 / 5 / 8 / 17 | 2 → 2 | 370 → 338 | 1580 → 1425 | 27.14 → 26.72 |
| PNG and JPEG | 16 | 2 / 5 / 7 / 15 → 2 / 5 / 7 / 12 | 0 → 0 | 295 → 293.5 | 1290 → 1290 | 21.58 → 21.87 |
| Flex, 72 links | 16 | 2 / 5 / 8 / 21 → 2 / 4 / 6 / 26 | 2 → 1 | 331.5 → 272.5 | 1255 → 1120 | 20.92 → 20.62 |
| News, no logo | 16 | 3 / 6 / 9 / 27 → 3 / 6 / 7 / 14 | 4 → 0 | 388 → 392 | 1605 → 1540 | 27.17 → 26.54 |
| Four repeated pairs | 16 | 2 / 4 / 6 / 10 → 2 / 4 / 6 / 31 | 0 → 3 | 237.5 → 233.5 | 990 → 980 | 20.34 → 20.59 |

| Input | Through first draw (ms) | First draw (ms) | Instructions per process (M) |
| --- | ---: | ---: | ---: |
| Grid, 72 links | 13 → 13 | 7 → 7 | 10241 → 8349 |
| News, logo | 23.5 → 24 | 13 → 13.5 | 13073 → 10777 |
| PNG and JPEG | 17.5 → 18 | 4 → 4 | 9798 → 9484 |
| Flex, 72 links | 13 → 13 | 7 → 7 | 10345 → 8396 |
| News, no logo | 24 → 24 | 14 → 14 | 13184 → 10980 |
| Four repeated pairs | 17 → 17 | 3 → 3 | 7090 → 6703 |

On Grid the candidate retired fewer instructions in all 16 pairs, used less CPU in 14, and had lower peak RSS and elapsed scroll time in 11. The median final return fell from 41 to 37.5 ms, though the p95 and p99 movement times rose by 1 and 2 ms. The galleries used 0.29 and 0.25 MiB more peak memory. The repeated gallery had three movements above 16 ms. The news case without a logo had a 4 ms higher total at the median. These comparisons retain all outliers.

## Implementation and checks

[Scroll](Scroll.bend) still draws each newly exposed area from the current page and reuses exact pixels inside the safe overlap.

- In an 8 px square shifted by 2 or 6 px, two outputs need the same middle source square. Splitting it once gives both halves. The neighboring squares supply the remaining rows. The general path handles other cuts.
- The renderer queries the paint list once for each 64 px boundary cell. Inside it, the renderer skips tiles covered by the toolbar or outside the viewport, reuses safe pieces and paints the remaining 16 px tiles at full resolution. The original 64 px margin for filtering ink stays conservative. The operation preserves the previous frame budget and exact scroll distance.

[ScrollCheck](ScrollCheck.bend) checks every pixel for seven non-aligned cuts through a distinct-color pattern and both sides of all 63 solid boundaries. It compares 48 more frames across the 64, 128, 256 and 512 px boundaries and the full-redraw guard in both directions. [EdgeSuite](EdgeSuite.bend) compares 128 Grid and 128 Flexbox movements against independent full redraws. Existing 1× and 2× checks cover mixed events, focus, links, table rows, SVG and captured PNG and JPEG images. The chosen renderer had 73,987 non-leaf positions at each return to the top. Initial captures of the link layouts, four responsive samples and both saved news pages matched 0.12.1 byte for byte.

## Reproduce without a window

Use the [pinned compiler, fonts and saved inputs](GRID-SCROLL.md#reproduce-offline). For 0.12.1 (`f12a829`), copy only ReleaseProbe into that revision. The same probe runs on both production versions. Run the expanded EdgeSuite on the new one.

```sh
export BEND_LIB="$PWD/build/hub"
for entry in ReleaseProbe GridBench EdgeSuite; do
  bun ../bend/bend2/main.ts "experiments/web/$entry.bend" -o "build/svg/$entry"
done
build/svg/EdgeSuite
for layout in grid flex; do
  for mode in normal held tree; do
    build/svg/ReleaseProbe "$layout" "$mode"
  done
  /usr/bin/time -l build/svg/GridBench "$layout" cards time
done
/usr/bin/time -l build/svg/ReleaseProbe grid long
```

The [phase records](release-phases.tsv) keep all 128 values per interval in movement order. Preparation includes the previous log write, input, overlap checks and visible runs. Paint includes the index and body. The seam combines the toolbar with the body. Consume drops the held image or checks a constant control. Tree mode walks every node and stays outside timed runs. The process log stores raw RSS in bytes and CPU as user plus system time. Use GridBench with `current time`, `prior time`, `gallery scroll` and `dense scroll` for controls.
