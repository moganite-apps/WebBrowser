# Scroll stalls in dense pages

These measurements describe 0.10.3. The [14 px follow-up](SUBTILE.md) covers exact reuse between tile boundaries.

## What happened

In the [128-move runs](REGIONS.md#navigation-and-speed) both maxima occurred in round 10 on the paragraph page. The two processes ran consecutively. Movement 48 took 82 ms on 0.10.1 and movement 61 took 85 ms on 0.10.2. In the other eleven rounds these same positions took 6–7 and 5–9 ms respectively. The following two moves were also slow on both builds. There was no window, presentation, network or image decoding in either case.

Across each entire slow process, macOS recorded 126,824 and 64,910 involuntary context switches, compared with medians of 43,289 and 46,178. Retired instruction counts were within 3% of each build's median. This is consistent with delays under load. Process counters cannot identify why any one frame stalled.

[ScrollTrace](ScrollTrace.bend) separates six intervals in the old full-body path. Across eight more runs per input, rasterization accounted for 53% of elapsed time for paragraphs and 54% for tables. During one table run three consecutive moves took 85, 80 and 60 ms. Their breakdown illustrates how the stalls can move between stages.

| Move | Gap incl. logging | Event and toolbar extraction | Glyph runs | Region index | Raster | Overlay and seam |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 29 | 0 | 4 | 1 | 1 | 79 | 0 |
| 30 | 0 | 48 | 23 | 1 | 8 | 0 |
| 31 | 0 | 15 | 1 | 1 | 43 | 0 |

The maximum final composition time across all 2,048 moves was 1 ms. The probes include work done when releasing old data. The original 82 and 85 ms samples had no internal probes, so these later splits cannot be assigned to them.

## Reuse the overlap

[Scroll](Scroll.bend) shares aligned pieces of the last visible image during a pure vertical scroll. The only source image is the one already returned by the previous frame. The new frame keeps the same glyph runs a complete draw would keep. It redraws the exposed edges and preserves the toolbar at its exact 52 point boundary.

- [The event loop](main.bend) tracks wheel-only batches while consuming the original events. Resizing, polling pending content, navigation, editing, changed focus or toolbar state all prevent reuse.
- Only styled pages without image slots at 2× qualify. The displacement in physical pixels must be a nonzero multiple of 16 and leave more than 320 px of overlap including the toolbar. Smaller unaligned steps and large jumps retain the previous renderer.
- The copy excludes a 16 px margin at each end. For lines entering or leaving the visible set, actual mask bounds must clear the shared band. The renderer paints the full body when the check fails. It splits the edges to 128 px and descends further within the band until source and destination align. No interpolation or scaling is involved.

## Cost of 128 moves

All comparisons are windowless, on the same Mac at 800 × 560 points, 2×. The [Footprint](Footprint.bend) long mode moves 128 physical pixels per step. It reverses every 16 steps, ending at the top. The first series ran under substantial load. Each build used a fresh process per trace. Times are in milliseconds. Scroll quantiles pool all moves per input and version. The count above 16 ms is over that same pool. Totals, peak RSS and process CPU are medians. CPU includes all workers, font loading, first draw and shutdown. Each cell compares 0.10.2 → reuse.

| Input | Pairs | Scroll p50 / p95 / p99 / max | >16 ms | Total scroll | CPU | Peak RSS (MiB) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| inline | 6 | 11 / 27 / 34 / 38 → 4 / 10 / 20 / 33 | 164 → 10 | 1580.5 → 676.5 | 5565 → 2330 | 27.48 → 24.13 |
| table | 6 | 6 / 12 / 16 / 24 → 2 / 3 / 4 / 5 | 5 → 0 | 886.5 → 313 | 3460 → 1590 | 21.38 → 19.41 |

All 12 pairs used less CPU, peak memory and elapsed scroll time. Median instructions retired fell by 61% on each input. This reduction in work is independent of interpreting large variations in wall time. No slow frames were removed.

A second series under heavier load reversed the initial build order. It also ran the full-redraw navigation control in a separate process. The table below covers only the 128-move traces.

| Input | Pairs | Scroll p50 / p95 / p99 / max | >16 ms | Total scroll | CPU | Peak RSS (MiB) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| inline | 4 | 18 / 38 / 67 / 101 → 6 / 10 / 16 / 35 | 343 → 5 | 2237.5 → 735 | 6555 → 2215 | 27.06 → 24.75 |
| table | 4 | 8 / 18 / 26 / 54 → 3 / 7 / 11 / 16 | 36 → 0 | 1271 → 497.5 | 3625 → 1235 | 21.76 → 21.30 |

Across both series the 2,560 moves per version included 548 → 15 above 16 ms and 15 → 0 at or above 50 ms. The worst move took 101 → 35 ms. All 20 pairs improved elapsed scroll time, CPU and peak RSS. These results apply to the aligned scroll workload on this Mac. They cannot guarantee that another long stall will never happen.

## Small and unaligned steps

Under heavier system load we compared both paths within the same [ScrollBench](ScrollBench.bend) executable on the paragraph page. Every process executed 128 moves. The first mode of each pair alternated. The 16 and 48 px cases share pixels. At 14 px both modes must redraw the body to preserve exact alignment.

| Input | Pairs | Scroll p50 / p95 / p99 / max | >16 ms | Total scroll | CPU | Peak RSS (MiB) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 16 px | 4 | 30 / 56 / 74 / 232 → 7 / 16 / 23 / 34 | 483 → 25 | 4058.5 → 1000.5 | 6265 → 1815 | 24.52 → 23.41 |
| 48 px | 4 | 36 / 60 / 100 / 146 → 9 / 19 / 27 / 31 | 492 → 37 | 4890 → 1299.5 | 7165 → 2165 | 24.89 → 23.20 |
| 14 px | 4 | 29 / 51 / 82 / 290 → 33 / 52 / 66 / 79 | 482 → 485 | 3813 → 4138.5 | 6175 → 6280 | 24.14 → 24.23 |

For the two aligned sizes combined, 129 of 1,024 full redraws took at least 50 ms. No shared move reached 50 ms. Each aligned pair used less CPU and peak RSS. At 14 px median time rose from 29 to 33 ms and peak RSS rose by 0.09 MiB. The median instruction counts differed by less than 1%. There is no demonstrated gain on the unaligned path.

## Single-worker control

We repeated the same 128-move test with the stock runtime's `+RTS --threads 1 -RTS` option only for this diagnostic. The Mac was under heavier load and the test suite was compiling. The serial runs had as many as 147 page faults per process, compared with 12 in the first series. Compare within this series only. The new path spent less CPU in every pair, but retained 0.79 MiB more peak RSS on paragraphs and 0.59 MiB more on tables. While sharing subtrees the source frame remains live during the edge draw. The browser still uses the default worker count.

| Input | Pairs | Scroll p50 / p95 / p99 / max | >16 ms | Total scroll | CPU | Peak RSS (MiB) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| inline | 4 | 69 / 147 / 233 / 955 → 23 / 48 / 87 / 253 | 512 → 412 | 9456 → 2978.5 | 6865 → 2245 | 11.03 → 11.82 |
| table | 4 | 30 / 59 / 84 / 519 → 10 / 26 / 39 / 96 | 507 → 69 | 4174.5 → 1504.5 | 3225 → 1125 | 9.00 → 9.59 |

Long delays were also present in this control. Waiting for a second Bend worker is therefore unnecessary for a stall to occur. The test cannot separate OS scheduling, memory pressure and other runtime work.

## Controls outside the fast path

[StyleBench](StyleBench.bend) navigates, draws complete frames and goes Back. It does not invoke the scroll fast path. Six alternating pairs using the combined test executables gave the following medians under heavy system load. More test code is linked into the new binary. These process peaks include that difference.

| Page | Page start after fonts (ms) | Back (ms) | CPU (ms) | Peak RSS (MiB) |
| --- | ---: | ---: | ---: | ---: |
| Table | 36.5 → 33.5 | 27.5 → 29.5 | 545 → 535 | 19.63 → 20.05 |
| Paragraphs | 38.5 → 39 | 45.5 → 53 | 880 → 880 | 23.05 → 23.59 |
| Flex column | 38 → 46 | 53.5 → 52.5 | 840 → 865 | 22.23 → 22.43 |

The second set of six pairs per input used the opposite starting order. Page start medians were 19 → 19 ms (table), 24 → 23.5 ms (paragraphs) and 22.5 → 22.5 ms (flex). The increases in page start did not repeat. The peak differences ranged from −0.33 to +0.34 MiB. Full-redraw scroll maxima for paragraphs rose from 15 to 37 ms in this set. In the smaller Footprint binaries, the four Back controls per input in `repeat` had page start medians of 23 → 27 ms for tables and 34.5 → 27.5 ms for paragraphs. The data do not establish a general improvement for navigation.

[Gallery replays](scroll-gallery.tsv) used [Replay](Replay.bend) in field mode with saved PNG and JPEG tiles, four pairs followed by four more starting in reverse order. The first edit took a median of 1 ms in both versions in both series. The home draw including font preparation rose from 24.5 to 40.5 ms, then fell from 18.5 to 17 ms on repeat. Median movement took 11 → 12 ms then 6 → 6 ms. The maxima were 35 → 61 and 40 → 18 ms. The image path still redraws the body. A windowless run does not measure Metal, native presentation or network time.

## Visual checks

[ScrollCheck](ScrollCheck.bend) compares the entire visible image after each of 97 moves with an independent fresh draw. The cases include two round trips, narrower windows, partial cells, fractional and unaligned motion, a large jump, a 1× window, coloured backgrounds and underlines. It also checks the mixed-event veto and a mask overlapping the band by a single pixel. [CoverageCheck](CoverageCheck.bend), [RegionCheck](RegionCheck.bend), table, CSS, inline, flex, image, history and address-edit checks passed. The two [TableCheck](TableCheck.bend) PNGs match the 0.10.2 captures byte for byte. The gallery replay reached the original offset and matched a fresh final draw.

## Reproduce without a window

Use the [pinned compiler and fonts](BROWSING.md#reproduce) on macOS. Run these from the browser root. The baseline for Footprint is [0.10.2](https://github.com/moganite-apps/WebBrowser/commit/b7d8539). The diagnostic trace invokes its full-body stages directly, even on this revision.

```sh
export BEND_LIB="$PWD/build/hub"
mkdir -p build/scroll
for name in Footprint ScrollTrace ScrollBench ScrollCheck; do
  bun ../bend/bend2/main.ts "experiments/web/$name.bend" -o "build/scroll/$name"
done
build/scroll/ScrollCheck
for page in table inline; do
  build/scroll/ScrollTrace "$page"
  /usr/bin/time -l build/scroll/Footprint "$page" long
done
for step in small medium unaligned; do
  /usr/bin/time -l build/scroll/ScrollBench "$step" full
  /usr/bin/time -l build/scroll/ScrollBench "$step" reuse
done
```

- [Phase samples](scroll-phases.tsv) contain one row per process. Each move lists the six integer millisecond intervals in the order above. Vertical bars separate moves.
- [Process measurements](scroll-runs.tsv) preserve run order within each series, alternating the first build every other round. RSS is in bytes. Process wall and user plus system CPU times have 10 ms resolution. Internal clocks use integer milliseconds. Percentiles use nearest rank. A dash means unmeasured.
- `sustained` pairs the original [measurements](region-runs.tsv) with counters from the same saved process logs. `Before` and `Wide` denote 0.10.1 and 0.10.2. For `trial`, `repeat` and `serial`, `Base` denotes 0.10.2 and `Shift` adds the new scroll path to the same [Footprint](Footprint.bend) workload. `sizes` uses [ScrollBench](ScrollBench.bend) through the combined offline test executable. The only switch is whether the scroll may reuse the previous image. `nav` and `confirm` use [StyleBench](StyleBench.bend) with the offline checks linked, including the visit to another page and return to the original offset. `Prior` is 0.10.2 and `Checks` is the new build.
