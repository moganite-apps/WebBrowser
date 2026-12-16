# Scrolling between tile boundaries

At 2× the event handler divides a 14 px movement by two. [Controls](../navigation/Controls.bend) rounds the accumulated position to whole logical points. The visible pixels must therefore move by exactly 14 physical pixels. In [0.10.3](SCROLL.md#small-and-unaligned-steps), a multiple-of-16 check rejected this movement before testing the overlap. A full body paint kept the toolbar and glyph runs but rasterized the visible page again.

## Moving the overlap

[Scroll](Scroll.bend) keeps the existing path for aligned moves. For other eligible moves it locates the two vertically adjacent squares covering each destination square in the shared band. It splits those neighbours locally until their children match the destination rows. For 14 px, the smallest shared squares are 2 × 2. Equal flat neighbours can stop immediately. Recombining four equal solid children keeps empty space compact through repeated changes of direction.

This uses only the last frame. There is no extra viewport, overscan cache, interpolation or snap to the tile grid. The renderer draws exposed edges and retains the existing safeguards for the toolbar, changes to the document, overhanging ink and mixed event batches. Only stable styled pages at 2× with no image slots qualify. Large jumps still repaint the body.

## Cost of 128 moves

The [windowless benchmark](ScrollBench.bend) runs at 800 × 560 points, 2×. Each process starts from a fresh page, reverses direction every 16 moves and checks that it ends at the top. The first mode alternates every round. Scroll quantiles pool the moves for each input and mode. Totals, process CPU and peak RSS are medians across processes. CPU includes font loading, the initial frame and shutdown on all workers. No outliers were removed. These tests measure the engine before Metal presentation, with no network requests.

### Same executable, full body → reuse

| Page and displacement | Pairs | Scroll p50 / p95 / p99 / max (ms) | >16 ms | Total scroll (ms) | CPU (ms) | Peak RSS (MiB) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Paragraphs, 14 px | 10 | 9 / 15 / 20 / 159 → 4 / 6 / 7 / 33 | 34 → 1 | 1217.5 → 468 | 4885 → 2050 | 27.11 → 22.59 |
| Table, 14 px | 18 | 5 / 8 / 16 / 136 → 2 / 4 / 5 / 50 | 23 → 3 | 654.5 → 282 | 3070 → 1430 | 21.89 → 18.44 |
| Paragraphs, 2 px | 6 | 8 / 9 / 13 / 22 → 3 / 4 / 6 / 21 | 5 → 1 | 984 → 349 | 4390 → 1685 | 26.68 → 22.17 |

All 28 pairs at 14 px reduced elapsed scroll time, CPU and peak RSS. Median retired instructions fell by 66% on paragraphs and 63% on tables. Of 3,584 moves per mode at 14 px, 57 → 4 took more than 16 ms.

The 50 ms table move was number 29 in round 3 of `pconfirm`. Its neighbours took 14 and 34 ms. The same move in the next three cycles of that process took 4, 4 and 3 ms. All eight additional reuse runs in `ptable` took 2–3 ms at move 29, peaking at 7 ms across all positions. The delay did not recur at that offset. These counters cannot identify its cause.

### Matched executables, 0.10.3 → new renderer

| Page and displacement | Pairs | Scroll p50 / p95 / p99 / max (ms) | >16 ms | Total scroll (ms) | CPU (ms) | Peak RSS (MiB) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Paragraphs, 14 px | 8 | 8 / 13 / 18 / 27 → 3 / 6 / 9 / 16 | 17 → 0 | 941.5 → 405 | 4215 → 1880 | 27.47 → 22.23 |
| Paragraphs, 16 px | 8 | 4 / 6 / 8 / 18 → 4 / 5 / 7 / 13 | 1 → 0 | 526 → 522 | 3075 → 3070 | 22.31 → 22.25 |
| Paragraphs, 48 px | 8 | 5 / 6 / 8 / 13 → 5 / 6 / 7 / 9 | 0 → 0 | 593.5 → 595 | 3215 → 3220 | 22.84 → 23.00 |
| Paragraphs, 128 px | 8 | 4 / 5 / 6 / 8 → 4 / 5 / 6 / 19 | 0 → 1 | 476.5 → 468 | 2120 → 2075 | 23.50 → 23.58 |

For `pmatched`, both executables use the unmodified 0.10.3 ScrollBench driver. Only the imported scroll renderer changes. The new renderer won all eight 14 px pairs on elapsed scroll time, CPU and peak memory. The 1,024 new moves at that distance all took 16 ms or less. The medians for aligned moves stayed at 4, 5 and 4 ms. Median peak RSS changed by −0.06, +0.16 and +0.08 MiB respectively. A single 128 px move took 19 ms on the new build. These measurements do not bound future stalls.

### Other controls

[StyleBench](StyleBench.bend) opens the page, scrolls with complete draws, visits a link and returns. Six pairs per input gave page start medians after font preparation of 22.5 → 22.5 ms for paragraphs and 18 → 18 ms for tables. Back took 19.5 → 19 ms and 12 → 12 ms. This control excludes app launch and window creation.

The first cross-build comparison (`ppairs`, `paligned`) linked additional tests into the new executable. The aligned inputs showed up to 0.63 MiB higher median peak RSS. The matched runs above use identical benchmark source to control for that difference.

| Page and displacement | Pairs | Scroll p50 / p95 / p99 / max (ms) | >16 ms | Total scroll (ms) | CPU (ms) | Peak RSS (MiB) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Paragraphs, 14 px | 8 | 10 / 14 / 19 / 32 → 3 / 5 / 6 / 7 | 13 → 0 | 1251 → 458.5 | 4970 → 2055 | 26.78 → 22.80 |
| Paragraphs, 16 px | 5 | 4 / 5 / 6 / 8 → 4 / 5 / 6 / 6 | 0 → 0 | 529 → 518 | 3120 → 3160 | 22.53 → 22.67 |
| Paragraphs, 48 px | 5 | 5 / 6 / 6 / 11 → 5 / 6 / 6 / 14 | 0 → 0 | 581 → 587 | 3310 → 3260 | 22.34 → 22.97 |
| Paragraphs, 128 px | 5 | 4 / 4 / 5 / 7 → 4 / 5 / 5 / 7 | 0 → 0 | 456 → 464 | 2070 → 2070 | 22.98 → 23.42 |

## Checks

[ScrollCheck](ScrollCheck.bend) compares every visible pixel with a fresh independent render after each of 197 moves. It includes 16 steps down and 16 back at 14 px on both paragraphs and tables. Two mixed sequences cover every even remainder modulo 16, changes of direction, a shift larger than a 128 px block and partial edges. The earlier 128 px round trips, clipped text, underlines, large jumps, fractional input and 1× cases remain in the suite. [CoverageCheck](CoverageCheck.bend) and [RegionCheck](RegionCheck.bend) also passed.

## Reproduce without a window

Use the [pinned compiler and fonts](BROWSING.md#reproduce) from the browser root.

```sh
export BEND_LIB="$PWD/build/hub"
mkdir -p build/subtile
for name in ScrollBench ScrollCheck; do
  bun ../bend/bend2/main.ts "experiments/web/$name.bend" -o "build/subtile/$name"
done
build/subtile/ScrollCheck
for step in unaligned table tiny small medium large; do
  /usr/bin/time -l build/subtile/ScrollBench "$step" full
  /usr/bin/time -l build/subtile/ScrollBench "$step" reuse
done
```

[Raw measurements](subtile-runs.tsv) preserve process order within each series, peak RSS in bytes, process counters and all move times in milliseconds. Process CPU and wall time have 10 ms resolution. The move timer uses integer milliseconds. Percentiles use nearest rank. A dash denotes an unmeasured field.

- `pcontrol` checks both modes on the [0.10.3 baseline](https://github.com/moganite-apps/WebBrowser/commit/a6cb8d7) while the new tests compiled. Both modes use a full body draw at 14 px on that revision.
- `ptrial`, `pconfirm` and `ptable` form the same-executable comparison. The second series starts with reuse. `unaligned` and `table` are the 14 px paragraph and table cases. `tiny`, `small`, `medium` and `large` are 2, 16, 48 and 128 px on paragraphs.
- `Old` and `Twin` use the baseline ScrollBench source with the old and new renderers respectively. `New` links the revised ScrollBench with ScrollCheck, RegionCheck, CoverageCheck and StyleBench. `pnav` runs StyleBench through the previous (`Prior`) and current (`New`) combined test binaries.
