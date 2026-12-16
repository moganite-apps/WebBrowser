# Splitting scroll work by source column

**Keep the current defaults.** With four columns and seven workers, the share of main-thread samples waiting for the batch fell from 44.0% to 27.7% against the previous two-column prototype. Peak memory fell in every paired long replay. CPU rose in 29 of 30 pairs and the slow-step count worsened in the repeat. Both changes remain opt-in.

The [thread trace](SCROLL-WAIT.md) caught the coordinator waiting for a worker that had lost its core. Bend waits for every participating job at a batch boundary. Shortening the longest job can reduce the wait. It cannot make a preempted worker return to a core.

## What changed

The [four-column experiment](scroll-lanes.patch) splits the previous image by x before the renderer starts stitching rows. A vertical movement cannot cross a column boundary. Each column owns all four of its source squares, including neighbours just above or below a cut. Reassembling the four results restores the original quadrant order. The toolbar is retained separately. Frames with a root smaller than 1,024 px and solid roots use the ordinary traversal. The gallery, mixed events and full-redraw paths keep their existing rules.

On the 1,600 × 1,120 px fixture each column is 512 physical pixels wide. The rightmost column has just 64 visible pixels. The empty quadrants in a job's source preserve the original coordinates without retaining references to its neighbours. Partitioning the source changes when the old subtrees can be freed. It also changes which worker performs the release.

- `base` uses 0.12.2 with the default ten workers on this Mac.
- `two` uses [the previous split](scroll-columns.patch) with eight workers.
- `four`, `seven` and `six` use the same four-column binary with eight, seven and six workers respectively.

## Measuring the wait

Only the windowless replay was sampled. The macOS `sample` tool targeted its PID for a fixed interval after startup. In the main thread's call tree, count the direct calls from `pool_turn` to `_pthread_cond_wait` and `cthread_yield`. The first represents waiting for the batch and the second the short yield loop before sleeping. Count each parent once. The kernel calls below them are included in the same samples. Exclude the helper thread that normally sleeps, the other workers and the main thread's own work in `pool_rows`.

This is an estimate of the fraction of samples in those two calls. Sampling interrupts work, can miss short waits and cannot establish which thread caused a delay. Compare timings from separate unsampled processes. A reduction in the fraction waiting is useful only alongside equal or shorter total time, stable CPU and memory, and unchanged pixels.

| Series | Build | Replays | Main samples | Blocked | Yielding | Wait share |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| laneWait | base | 6 | 4807 | 2366 | 555 | 60.8% |
| laneWait | two | 6 | 4785 | 1667 | 338 | 41.9% |
| laneWait | four | 6 | 4725 | 1135 | 403 | 32.6% |
| laneWaitSeven | seven | 6 | 4835 | 1168 | 172 | 27.7% |
| laneWaitSeven | two | 6 | 4814 | 1926 | 191 | 44.0% |

The first sampling series used each of the six possible orders once. The share in the two wait calls fell in all six rounds from `base` to `two` and again from `two` to `four`. The pooled shares were 60.8%, 41.9% and 32.6%. The four-column coordinator also spent more of its samples in `pool_rows`, where it takes work alongside the other threads. Its lower wait share does not establish that the slowest worker finished sooner on every movement.

In the six alternating pairs in `laneWaitSeven`, the share fell in every pair, from 44.0% to 27.7% overall. That comparison changes both the split and the worker count. The first series isolates the split at eight workers. The [sample counts](lane-samples.tsv) include the full replay time as a check on the capture window. The table pools samples within each series, with wait share equal to (blocked + yielding) / main samples.

## Timing without the sampler

The [process records](lane-runs.tsv) cover 326 fresh processes and 111,616 movements. The long runs scroll Grid through 16 round trips of 32 movements at 14 physical pixels per step. Each three-build series rotates the order and reverses it every three rounds. Each two-build series alternates the first build. Compare within a series because background load varies. All slow movements are included.

| Series | Build | Runs | Total (ms) | CPU (ms) | Peak RSS (MiB) | p50 / p95 / p99 / p99.9 / max (ms) | >16 ms | ≥50 ms |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| lanePilot | base | 12 | 1153 | 4000 | 21.16 | 2 / 4 / 8 / 25 / 43 | 16 | 0 |
| lanePilot | two | 12 | 860 | 3445 | 20.07 | 2 / 3 / 4 / 17 / 42 | 7 | 0 |
| lanePilot | four | 12 | 811.5 | 3910 | 20.48 | 2 / 3 / 4 / 12 / 35 | 4 | 0 |
| lanePool | two | 12 | 1101.5 | 4120 | 20.1 | 2 / 5 / 8 / 19 / 44 | 10 | 0 |
| lanePool | seven | 12 | 1088 | 4640 | 19.45 | 2 / 4 / 5 / 9 / 23 | 2 | 0 |
| lanePool | six | 12 | 1125 | 4185 | 18.81 | 2 / 4 / 6 / 18 / 50 | 8 | 1 |
| laneCut | two | 10 | 1305.5 | 4645 | 20.07 | 2 / 4 / 6 / 9 / 13 | 0 | 0 |
| laneCut | grain | 10 | 1334.5 | 4715 | 20.03 | 2 / 4 / 7 / 14 / 28 | 4 | 0 |
| laneReuseRuns | two | 12 | 932.5 | 3710 | 20.05 | 2 / 3 / 3 / 6 / 19 | 1 | 0 |
| laneReuseRuns | reuse | 12 | 857 | 4225 | 20.37 | 2 / 2 / 3 / 7 / 17 | 3 | 0 |
| laneReuseRuns | light | 12 | 875 | 4040 | 19.61 | 2 / 2 / 3 / 6 / 8 | 0 | 0 |
| laneConfirm | seven | 18 | 921.5 | 4170 | 19.43 | 2 / 3 / 4 / 10 / 26 | 4 | 0 |
| laneConfirm | two | 18 | 963.5 | 3830 | 20.02 | 2 / 3 / 4 / 6 / 41 | 1 | 0 |
| laneConfirm | base | 18 | 1269 | 4450 | 21.17 | 3 / 5 / 6 / 9 / 19 | 2 | 0 |

At eight workers the four columns used more CPU and peak RSS in **all 12 pairs** against two columns. Seven workers recovered the memory cost. Over the 30 direct pairs in `lanePool` and `laneConfirm`, peak RSS fell in all 30 by a median of 0.60 MiB. CPU rose in 29 by a median paired difference of 415 ms per 512 movements. Fewer instructions did not translate to less CPU time.

Seven finished sooner in 19 pairs, later in ten and tied once. The median paired change was −28.5 ms, but the separate pooled medians rose from 995.5 to 1,046 ms. Those summaries answer different questions because the middle runs need not be paired. Per-movement p99 went from 6 to 5 ms. The maximum went from 44 to 26 ms. The count above 16 ms fell from 11 to six in total, but reversed from one to four in the confirmation series. Only eight pairs differed in that count. There is no reliable reduction in stalls yet.

The first two series and `laneConfirm` use the same executables as the sampling trials. The other two series are exploratory. `grain` keeps two columns and splits fully reused unaligned squares above 256 px. It took longer in seven of ten pairs. `reuse` and `light` are four columns with eight and seven workers, respectively, reusing existing quadrants for 8 px cuts instead of converting them to temporary records. CPU increased in all twelve `light` pairs. These three exploratory builds also used the compiler patch. They were dropped before pixel validation and are recorded for context only.

## Page controls

The `lanePages` series ran eight rounds per input. Values read **two columns with eight workers / four with eight / four with seven**. First draw includes parsing the saved input, layout and painting. Neither network nor Metal presentation is measured. Times and peak resident memory are process medians. CPU is user plus system time. Movement percentiles use nearest ranks on pooled steps. The 16 ms threshold counts long engine steps. Measuring missed display refreshes would require a presentation trace.

| Fixture | First draw (ms) | 128 moves (ms) | CPU (ms) | Peak RSS (MiB) | p99 (ms) | >16 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Grid, 72 links | 14 / 14 / 14 | 266 / 228 / 241 | 1035 / 1115 / 1085 | 19.3 / 19.81 / 19.28 | 4 / 4 / 4 | 0 / 0 / 0 |
| News, logo | 26 / 26 / 26 | 432.5 / 338.5 / 350 | 1455 / 1490 / 1450 | 25.76 / 26.16 / 24.9 | 6 / 5 / 5 | 0 / 0 / 0 |
| PNG and JPEG | 18 / 19.5 / 19 | 320.5 / 304.5 / 308 | 990 / 975 / 895 | 19.87 / 20.29 / 19.36 | 5 / 5 / 5 | 0 / 0 / 0 |
| Flex, 72 links | 13 / 13 / 14 | 254 / 230.5 / 242 | 1015 / 1110 / 1075 | 19.42 / 19.91 / 19.17 | 4 / 4 / 3 | 0 / 0 / 0 |
| News, no logo | 25 / 25 / 27 | 433 / 340 / 350 | 1430 / 1490 / 1430 | 25.31 / 25.61 / 24.65 | 6 / 5 / 5 | 0 / 0 / 0 |
| Four repeated pairs | 18 / 19 / 19 | 240.5 / 229 / 237 | 695 / 675 / 620 | 18.85 / 19.18 / 18.27 | 5 / 4 / 4 | 0 / 0 / 0 |

Median scroll time fell on all six inputs with seven workers, but first draw rose by 1–2 ms on four of them. None of the 18,432 short-run movements exceeded 16 ms.

All 14 pixel and behavior checks passed with seven and eight workers. They include all 256 Grid and Flexbox scroll frames against full redraws, both directions, fallback paths, SVG, link targets, tables and photos. With seven workers, initial PNGs for Grid, Flexbox and both news fixtures matched the previous images byte for byte.

### Keeping the tests buildable

The first attempt to compile a combined test program reached a 28.6 GB footprint before cancellation. This was the compiler process. The checker spent a long time on the fallback arms of the CSS color and property-name matches. The [optional compiler experiment](scroll-compiler.patch) separates the RGB parser from named colors and keeps the original longhand key outside the shorthand match. The extended CSS checks passed, including invalid values, RGB, hex, named colors and shared prefixes. The two test programs were built separately.

The `base`, `two`, `four`, `seven` and `six` long replays did not use the CSS patch. In the short page trials only the four-column builds used it. Those opening differences include the CSS and entry-point changes. The gallery traversal itself is unchanged. The 0.12.2 build used neither patch. [0.13.0](SELECTORS.md) includes the CSS changes and keeps the original scroll path.

## Reproduction

Start from revision `63ea8bb` for these historical patches. Use the [pinned toolchain and offline inputs](GRID.md#reproduce-without-opening-a-window) on macOS. Use a separate source copy per renderer. Use either `scroll-columns.patch` or `scroll-lanes.patch` per experimental copy. Both apply directly to the default renderer. The long replays and samples used [ReleaseProbe](ReleaseProbe.bend) at `0f93024` for the original comparisons. The four-column long executable used a local copy of the same compiler and scheduler without the window clipboard binding. The replay never opens a window or calls that binding. The full-page trial used the same four-column renderer with the simplified CSS matches described above.

```sh
export BEND_LIB="$PWD/build/hub"
unset BENDRTS
# In the four-column copy only
git apply --check experiments/web/scroll-lanes.patch
git apply experiments/web/scroll-lanes.patch
bun ../bend/bend2/main.ts experiments/web/ReleaseProbe.bend -o build/svg/ReleaseProbe
# For the page and pixel tests only
git apply experiments/web/scroll-compiler.patch
bun ../bend/bend2/main.ts experiments/web/LaneBench.bend -o build/svg/LaneBench
bun ../bend/bend2/main.ts experiments/web/CssCheck.bend
for n in 7 8; do
  build/svg/LaneBench +RTS --threads "$n" -RTS check
  /usr/bin/time -l build/svg/ReleaseProbe +RTS --threads "$n" -RTS grid long
  /usr/bin/time -l build/svg/LaneBench +RTS --threads "$n" -RTS grid cards time
done
```

For the other fixtures replace `grid cards time` with `flex cards time`, `current time`, `prior time`, `gallery scroll` or `dense scroll`. The previous two-column control used the original [GridBench](GridBench.bend) directly. [LaneBench](LaneBench.bend) runs that same entry point or [EdgeSuite](EdgeSuite.bend) for `check`. Use `dump` instead of `time` for the Grid, Flexbox and news captures. Keep visual checks and profiler runs out of the timing series.

For a single wait sample use a fresh output name, select the PID of the replay only and check that the one-second sample is inside the 1,536 movements. Exclude both clock markers and the helper thread.

```sh
build/svg/ReleaseProbe +RTS --threads 7 -RTS grid schedule > build/svg/replay.out &
pid=$!
sleep 0.33
/usr/bin/sample "$pid" 1 1 -mayDie -file build/svg/replay.sample
wait "$pid"
grep -c '^step ' build/svg/replay.out
```
