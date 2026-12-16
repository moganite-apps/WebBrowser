# Long scroll pauses

**Keep 0.12.2 as the default.** A separate macOS experiment splits the old frame into two columns and uses eight Bend workers on the ten-core test Mac. Across 40 paired Grid runs the median for 512 movements fell from 1,060 to 834 ms (−21%), CPU from 3,945 to 3,405 ms (−14%) and peak RSS from 21.09 to 20.13 MiB. The prototype reduced elapsed time and CPU in 39 pairs each and peak RSS in all 40. Occasional stalls remain. The final repeat had more steps over 16 ms, and results on other pages were mixed. These are windowless engine timings.

## The two original stalls

Both were on the way back up. In the [0.12.2 process log](release-runs.tsv), `releaseLong` round 3 took 23 and 75 ms at steps 29 and 30. In `releaseTail` round 4, step 400 took 18 ms and step 403 took 59 ms. The two outliers ended at offsets 14 and 91 pt respectively. For each offset and direction, 768 visits across 48 runs had a median of 2 ms, p95 of 4 ms and just one movement above 16 ms. There is no repeatable slow row in this sample.

Neither run recorded per-step phases. The 75 ms process had 155,050 involuntary context switches against a median of 82,490.5. The 59 ms process had 81,523. Both logged two page faults. Whole-process counters cannot identify what the OS did during either step.

## Separating new spikes

[ReleaseProbe](ReleaseProbe.bend) repeats 16 round trips of 32 wheel events, moving 14 physical pixels per step at 2×. The `phases` mode uses the normal lifetime of the previous image. Every one of its 5,120 movements reused the overlap. Logging and the gap before the next event took at most 1 ms on each of the six slow steps. The worst movement took 45 ms in round 8, step 103. Rasterization took 34 ms and joining the toolbar while dropping the old frame took 11 ms.

The `pinned` mode holds the old image through the join, then consumes its last reference in a separate interval. In round 8, step 278 took 98 ms including 89 ms of painting and 7 ms of release. Step 400 took 45 ms including 8 ms of painting and 35 ms of release. These traces show different sources of delay. Pinning changes ownership, so its latencies are diagnostic only. All phase times include time off CPU. The [phase log](tail-phases.tsv) preserves all 10,240 movements in order.

## Worker count

The pinned Bend runtime chooses its worker count before entering `main`. On this Mac the default was ten. Lower limits reduced CPU and memory, but failed other checks. The first series included a cluster of 19 of the default's 29 slow movements in one run. Loads differed across series, so compare only rows within the same series.

| Series | Variant | Runs | 512 moves (ms) | CPU (ms) | Peak RSS (MiB) | p50 / p95 / p99 / p99.9 / max (ms) | >16 ms | ≥50 ms |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| tailSurvey | def | 10 | 1691 | 5165 | 21.11 | 3 / 8 / 13 / 32 / 93 | 29 | 1 |
| tailSurvey | four | 10 | 1545.5 | 3385 | 17.30 | 2 / 6 / 9 / 16 / 89 | 5 | 1 |
| tailSurvey | two | 10 | 1584 | 2390 | 16.20 | 3 / 9 / 13 / 24 / 40 | 17 | 0 |
| tailPool | def | 8 | 1014 | 3815 | 21.27 | 2 / 3 / 3 / 11 / 23 | 1 | 0 |
| tailPool | four | 8 | 845 | 1955 | 17.47 | 2 / 2 / 3 / 4 / 11 | 0 | 0 |
| tailPool | six | 8 | 920.5 | 2740 | 18.67 | 2 / 3 / 3 / 4 / 5 | 0 | 0 |
| tailPool | eight | 8 | 959.5 | 3280 | 19.85 | 2 / 3 / 3 / 9 / 16 | 0 | 0 |
| tailFinal | def | 32 | 1112 | 4040 | 21.13 | 2 / 4 / 7 / 14 / 51 | 11 | 2 |
| tailFinal | eight | 32 | 1093 | 3540 | 19.73 | 2 / 4 / 6 / 18 / 53 | 20 | 1 |

Four workers increased the median time through first draw from 13 to 14.5 ms on Grid and 25 to 27.5 ms on the news page with a logo. Six increased the latter from 24 to 28 ms. Eight looked promising over eight runs, but in 32 fresh pairs the count above 16 ms rose from 11 to 20. In another 12 pairs of 128 moves, Grid went from 277.5 to 287.5 ms and Flexbox from 238.5 to 268 ms. The app keeps the runtime default.

## Two changes limited to scrolling

The `base` rows use the same 0.12.2 renderer in every series. In `tailVariants` each of the six possible orders ran twice.

- `group` handles the last four 64 px cells of each partial 128 px square sequentially inside the same job. It keeps the same clipping, overlap decisions, rasterization and assembly order.
- `cols` copies the toolbar before painting, then splits the previous frame down the vertical centerline. The left jobs see only the two left source quadrants and the right jobs see only the two right quadrants. Vertical movement cannot cross that line. This allows either side to be freed independently. In the first test it cut elapsed time in 11 of 12 pairs but increased peak RSS in every pair. Median peak footprint rose from 18.60 to 19.18 MiB.
- `tailRepeat` compares grouped edges directly against the default over 40 more pairs. It was faster in 20 and slower in 20. The median paired difference was just −0.5 ms per 512 movements. Its lower maximum hides 11 additional movements above 16 ms and higher p95 and p99.
- `tailMix` uses the same split as `cols` with eight and nine workers. The reference still uses ten.

| Series | Variant | Runs | 512 moves (ms) | CPU (ms) | Peak RSS (MiB) | p50 / p95 / p99 / p99.9 / max (ms) | >16 ms | ≥50 ms |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| tailVariants | base | 12 | 1069.5 | 3925 | 20.87 | 2 / 3 / 4 / 5 / 7 | 0 | 0 |
| tailVariants | group | 12 | 1078 | 3985 | 21.05 | 2 / 3 / 4 / 4 / 6 | 0 | 0 |
| tailVariants | cols | 12 | 869.5 | 3940 | 21.46 | 2 / 3 / 3 / 10 / 17 | 1 | 0 |
| tailRepeat | base | 40 | 1441 | 4690 | 21.09 | 3 / 7 / 12 / 46 / 177 | 110 | 15 |
| tailRepeat | group | 40 | 1346 | 4560 | 21.00 | 3 / 8 / 14 / 37 / 158 | 121 | 13 |

## Scheduling and elapsed time

In the 40 baseline runs of `tailRepeat`, the 20 with fewer involuntary context switches had six steps above 16 ms. The other 20 had 104, including 14 of the 15 steps of at least 50 ms. Median switches rose from 53,810 to 184,064.5 while median instructions rose from 29.67 to 31.18 billion. The grouped version showed the same pattern (9 and 112 slow steps). Even the 177 ms outlier occurred in a pair where **both** processes recorded over 220,000 involuntary switches.

This is an association within each build. Slower runs also have more time to accumulate switches. The per-process numbers cannot distinguish host contention from time spent waiting for other Bend workers. The [thread scheduling follow-up](SCROLL-WAIT.md) aligns per-thread execution and wait intervals with movement boundaries and tests smaller worker pools.

## Checking the combination

The `tailMix` and `tailConfirm` trials covered 20,480 steps per configuration. The first used 16 rounds. The second started in reverse order and ran 24 more. In each series the order rotated, then reversed. Counts over 16 ms for the eight-worker trial went from 23 to 14 in the first series but from four to seven in the repeat. Eight of the 40 runs at baseline and eight of the 40 split runs with eight workers had a slow step. Each of the three configurations had one step of at least 50 ms. Nine workers had the fewest slow Grid steps, but weaker memory savings and a 93 ms news step in the controls.

| Series | Variant | Runs | 512 moves (ms) | CPU (ms) | Peak RSS (MiB) | p50 / p95 / p99 / p99.9 / max (ms) | >16 ms | ≥50 ms |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| tailMix | base | 16 | 1272.5 | 4540 | 21.11 | 2 / 5 / 9 / 24 / 59 | 23 | 1 |
| tailMix | eight | 16 | 933.5 | 3710 | 20.15 | 2 / 4 / 6 / 26 / 50 | 14 | 1 |
| tailMix | nine | 16 | 1009 | 4185 | 20.77 | 2 / 4 / 6 / 21 / 56 | 11 | 1 |
| tailConfirm | nine | 24 | 835.5 | 3630 | 20.77 | 2 / 3 / 5 / 9 / 36 | 2 | 0 |
| tailConfirm | eight | 24 | 818.5 | 3370 | 20.13 | 2 / 2 / 4 / 11 / 40 | 7 | 0 |
| tailConfirm | base | 24 | 1050.5 | 3880 | 21.05 | 2 / 3 / 4 / 7 / 36 | 4 | 0 |
| Pooled | base | 40 | 1060 | 3945 | 21.09 | 2 / 4 / 6 / 18 / 59 | 27 | 1 |
| Pooled | eight | 40 | 834 | 3405 | 20.13 | 2 / 3 / 5 / 17 / 50 | 21 | 1 |
| Pooled | nine | 40 | 855.5 | 3665 | 20.77 | 2 / 3 / 5 / 14 / 56 | 13 | 1 |

The six controls below show **default / split with eight / split with nine**, with 12 rounds per page in `tailPages`. With eight workers the median paired change through first draw was zero on each page. The independent medians differed by +1 ms on news with a logo and −1 ms on the gallery. Over 9,216 movements per configuration there were one, three and eight slow steps respectively. Two additional Flexbox steps exceeded 16 ms with eight workers.

| Fixture | Through first draw (ms) | 128 moves (ms) | CPU (ms) | Peak RSS (MiB) | p99 (ms) | >16 ms | ≥50 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Grid, 72 links | 12 / 12 / 12 | 215.5 / 179.5 / 175 | 880 / 785 / 810 | 20.39 / 19.55 / 20.12 | 3 / 2 / 5 | 0 / 0 / 0 | 0 / 0 / 0 |
| News, logo | 22 / 23 / 22.5 | 293.5 / 257 / 267.5 | 1220 / 1030 / 1120 | 26.56 / 25.23 / 25.91 | 6 / 3 / 6 | 0 / 0 / 3 | 0 / 0 / 1 |
| PNG and JPEG | 17 / 16 / 17 | 230 / 220.5 / 224.5 | 1025 / 790 / 895 | 21.80 / 19.84 / 20.94 | 5 / 5 / 4 | 0 / 0 / 0 | 0 / 0 / 0 |
| Flex, 72 links | 12 / 12 / 12 | 223 / 179 / 182.5 | 910 / 770 / 840 | 20.35 / 19.57 / 20.08 | 3 / 4 / 4 | 0 / 2 / 1 | 0 / 0 / 0 |
| News, no logo | 22 / 22 / 22 | 283 / 260.5 / 257.5 | 1170 / 1035 / 1095 | 26.15 / 25.34 / 25.88 | 4 / 4 / 4 | 1 / 1 / 2 | 0 / 0 / 0 |
| Four repeated pairs | 16 / 16 / 16 | 176 / 166 / 171 | 740 / 540 / 620 | 20.70 / 18.95 / 19.80 | 3 / 4 / 3 | 0 / 0 / 2 | 0 / 0 / 0 |

The experimental build uses eight workers for its balance of CPU, RSS and scroll time across these pages. This applies to the whole process and can affect helpers that inherit its environment. Recheck on other machines before changing the default. The tests exclude network requests, helper startup, native keyboard latency and the compositor.

## Visual checks and macOS build

Both split configurations passed all 14 [EdgeSuite](EdgeSuite.bend) checks. That includes 256 Grid and Flexbox movements and 48 edge and fallback frames compared with full redraws, plus tables, SVG, PNG and JPEG checks. Grid, Flexbox and the two saved news images matched the reference captures byte for byte.

The separate **Navegador Teste** bundle (0.12.3, build 24) uses [this Bend patch](scroll-columns.patch) and the normal `main.bend` entry point. Its identifier is `local.webbrowser.navegador.columns` and its Info.plist sets `LSEnvironment.BENDRTS` to `--threads 8` for Launch Services. A windowless Bend program using `IO.thread_count()` reported ten workers without an override, and eight and nine with the respective bundle settings. Direct executable launches need the explicit runtime option. The app was compiled and checked after archive extraction. The native window was never launched.

## Reproduction

Use the [compiler, fonts and local fixtures](GRID-SCROLL.md#reproduce-offline) pinned for this experiment. Compile [GridBench](GridBench.bend), [ReleaseProbe](ReleaseProbe.bend) and [EdgeSuite](EdgeSuite.bend) as in the [previous experiment](FRAME-RELEASE.md#reproduce-without-a-window). The unpatched renderer matches `11c5113`. Use a separate source copy for the split prototype. No network, windows, Metal presentation or injected desktop events are involved.

```sh
unset BENDRTS
for mode in long phases pinned; do
  /usr/bin/time -l build/svg/ReleaseProbe grid "$mode"
done
for n in 2 4 6 8; do
  /usr/bin/time -l build/svg/ReleaseProbe +RTS --threads "$n" -RTS grid long
done
BENDRTS="--threads 8" /usr/bin/time -l build/svg/GridBench grid cards time
build/svg/EdgeSuite

# In the separate copy, with BEND_LIB set to that copy's hub
git apply --check experiments/web/scroll-columns.patch
git apply experiments/web/scroll-columns.patch
for entry in ReleaseProbe GridBench EdgeSuite; do
  bun ../bend/bend2/main.ts "experiments/web/$entry.bend" -o "build/svg/$entry"
done
for n in 8 9; do
  /usr/bin/time -l build/svg/ReleaseProbe +RTS --threads "$n" -RTS grid long
  BENDRTS="--threads $n" build/svg/EdgeSuite
done
```

The [process log](tail-runs.tsv) includes all timings, even the slowest. Use the order column within each series. `def` uses the default pool. In `poolFour`, `pool6`, `pool8` and `poolFinal`, old and new are the same executable with the default and 4, 6, 8 and 8 workers respectively. In `tailPages`, old is the default renderer and eight and nine use the split patch. The 128-step fixtures are Grid (`cards`), Flexbox (`flex`), news with and without the logo (`current`, `prior`), and the two image galleries (`gallery`, `dense`). The 512-step runs use Grid. A vertical bar separates successive step times in ms. The phase log joins by series and order. In `phases`, seam includes release. In `pinned`, prepare covers the gap through the overlap check and paint includes indexing. Dashes mark fields that were not measured separately.

Tables show process medians, including the sum of step times, user plus system CPU, and the peak resident set in MiB. Percentiles use nearest ranks over pooled movements. Opening means processing the saved page through its first draw. Neither that clock nor scroll includes presenting a frame. The long replay reads the clock before printing each step, so the next interval includes logging. The 16 ms cutoff counts slow engine steps. Actual dropped display frames require a presentation trace.
