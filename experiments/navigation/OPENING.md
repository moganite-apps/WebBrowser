# What delayed the first frame?

**Use the single-pass builder for redraws at 2×.** The first frame keeps the original renderer. The same choice applies to `Caderno bins`. The `original`, `1x` and `reuse` options retain the previous renderer. The [Android experiment](ANDROID.md) remains independent.

The earlier [450 and 477 ms openings](BINNING.md) have no internal timestamps. The candidate does not run before the first submission. In the follow-up, both modes showed spikes after a pause, including 990 and 1,012 ms with the original renderer. The strongest association was with the first pixel pass when Metal was enabled.

The [Metal follow-up](METAL.md) reproduces the wait without a window and measures the effect of shared buffer size from process launch through first focus.

## Paired launches

[Opening](Opening.bend) uses one executable and an identical instrumented first frame. Each pair starts a fresh process after at least 12 seconds without the test window, then another immediately after exit. The first mode alternates in balanced blocks. Each mode has equal representation in each slot. The machine stayed running throughout.

| Mean host time, ms | [Metal after pause](profiles/opening-metal.txt) | Metal immediate | [CPU after pause](profiles/opening-cpu.txt) | CPU immediate |
| --- | ---: | ---: | ---: | ---: |
| Launches | 8 | 8 | 4 | 4 |
| Open window and set limits | 116.50 | 113.13 | 218.50 | 167.75 |
| Build cells | 3.38 | 4.25 | 3.00 | 4.00 |
| Produce first pixels | 348.00 | 100.00 | 4.50 | 4.25 |
| First presentation call | 121.13 | 95.38 | 113.25 | 99.75 |
| **Through first submission** | **613.25** | **337.25** | **366.25** | **300.50** |

With Metal enabled, 248 of the 276 extra milliseconds on average fell in `Frame.full` through image assembly. The [1,012 ms opening](profiles/opening-metal.txt#L37) spent 653 ms there, 215 ms in the presentation call and 3 ms building cells. These clocks include waits on the host. They cannot distinguish driver initialization, scheduling and execution on the GPU. CPU rasterization still uses the native presentation layer. The [visibility stall](../../PENDING.md) remains a separate issue.

## Decision and limits

In the [Metal launches](profiles/opening-summary.txt#L58), median opening was 401 ms with the original path and 361.5 ms with the candidate. Both use the same opening code. The first focus change, where the candidate actually starts, averaged 16.13 and 9.63 ms respectively. Mean process CPU fell from 3.45 to 3.02 seconds. Peak RSS rose from 121.64 to 121.98 MiB, with a 0.20 MiB difference in median peak RSS. The sample cannot rule out a small cost.

The separate CPU launches had a worse whole-frame p95 with the candidate (27 to 30 ms). [Steady](Steady.bend) controls for process variation by alternating complete 11-action cycles in one window, then reversing the starting mode in a second process. It leaves the painter uninstrumented. Each backend produced 176 frames per mode.

| Whole-frame mean / p95 / maximum, ms | Original | Single pass |
| --- | ---: | ---: |
| Metal | 22.69 / 30 / 46 | 17.74 / 24 / 40 |
| CPU | 20.28 / 28 / 42 | 16.68 / 21 / 29 |

[All four windows](profiles/opening-steady.txt) improved mean and p95. Back and scroll p95 improved in the pooled results for both backends. Presentation alone sometimes took longer. The Metal presentation mean rose from 1.48 to 1.64 ms. [DrawCheck](DrawCheck.bend) verified the default policy, fallback, five openings, 110 navigation frames and four edge cases on CPU and Metal with zero differing pixels. The change addresses redraws. First-use latency remains open.

## Reproduce

Use the [navigation setup](NAVIGATION.md#reproduce), 800 × 560 pt at 2×, ten workers and prepared fonts. The measurements used the same Apple M5 Mac and compiler as the [previous test](DRAWING.md). Prebuild the GPU programs. Opening starts at font loading and ends after the first submission and event checks. The first focus change and all 44 later actions are recorded separately. Two attempts stopped on input before completing pair six. Both were retried from the start of the pair. Every complete run is included.

```sh
for name in Opening Steady OpenReview DrawCheck; do
  bun ../bend/bend2/main.ts "experiments/navigation/$name.bend" -o "build/navigation/$name"
done
for name in Opening Steady DrawCheck; do
  build/navigation/"$name" +RTS --gpu-build -RTS
done
build/navigation/OpenReview > build/navigation/opening-summary.txt
cmp build/navigation/opening-summary.txt experiments/navigation/profiles/opening-summary.txt
for gpu in on off; do
  build/navigation/DrawCheck +RTS --gpu "$gpu" -RTS
  for first in original bins; do
    build/navigation/Steady +RTS --gpu "$gpu" -RTS "$first"
  done
done
sleep 12
/usr/bin/time -l build/navigation/Opening +RTS --gpu on -RTS original
/usr/bin/time -l build/navigation/Opening +RTS --gpu on -RTS bins
```

For the full series, use the pair order in [OpenReview](OpenReview.bend). Prefix each three-line output with the pair number and `idle` or `next`, then append normalized real/user/sys and maximum RSS from macOS time. The phase line lists fonts, window, scale, layout, first frame, draw breakdown and focus. Frame fields are setup/draw/present/events. Draw fields are glyphs/placement/toolbar/cells/pixels. Replay verifies counts, order, timing sums and the within-window statistics.
