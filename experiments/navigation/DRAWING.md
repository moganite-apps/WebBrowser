# What took time when going back?

**Composition accounted for 79% of measured drawing time on the return from the market story to the index.** Building the tree of 64 px cells is the first place to investigate. Leave the reader and its cache defaults unchanged while testing it.

The [original 88 ms frame](profiles/standard.txt#L18) is frame 20 of run 5 with layout reuse enabled. It spent 4 ms preparing the page, 82 ms drawing, 1 ms in `Window.frame` and 1 ms handling events. The original trace has no timestamps inside those 82 ms. A later spike in the same workload can identify a candidate without establishing what happened in that frame.

## Native window

Frame 20 is action 9 of the second [cycle](Trace.bend). Back goes from `feira.html` to `index.html`. The spare layout is for the cinema, so the index misses the cache. No glyph runs survive the page change. The other return to the index, action 11, can reuse the layout. [DrawCheck](DrawCheck.bend) checks the miss and the empty line cache.

[Four native launches](profiles/draw-phases.txt) produced 704 frames at 800 × 560 pt, 2×, Metal, ten workers on an Apple M5 with 24 GiB and macOS 26.6.2. Each process alternated complete 11-action cycles of the original painter (A) and the timed path (B) in ABBA BAAB order twice. Startup and the initial focus change precede the cycles. The two reuse launches bracketed the two reload launches.

| Mean time, ms | Action 9, reuse (16) | Action 9, reload (16) | Action 9, both (32) | All Back actions (128) |
| --- | ---: | ---: | ---: | ---: |
| Page glyphs | 2.44 | 2.38 | 2.41 | 3.25 |
| Toolbar | 0.56 | 0.31 | 0.44 | 0.45 |
| Composition | 10.75 | 10.88 | 10.81 | 13.70 |
| **Drawing with probes** | **13.75** | **13.56** | **13.66** | **17.39** |
| Original drawing in control cycles | 10.94 | 12.81 | 11.88 | 15.61 |

For action 9, composition averaged 0.56 ms placing the page, 5.41 ms building cells and 4.84 ms generating pixels. Drawing peaked at 18 ms with probes and 20 ms without. The four frame-20 draws took 12, 15, 14 and 12 ms. The 82 ms draw did not recur in the native return to the index.

The original and instrumented action-9 frames averaged 16.91 and 18.94 ms end to end. Their presentation calls averaged 1.56 and 0.94 ms. Instrumented drawing averaged 1.78 ms longer. Treat stage times as estimates. The interactive [painter](Paint.bend) has no new clocks.

The slowest native Back drew for 74 ms in a control cycle returning to the market, so it has no phase split. The slowest instrumented draw took 79 ms while opening the market from a link, including 54 ms in page glyphs. That was a different action. The [summary](profiles/draw-summary.txt) retains opening, CPU time and peak RSS for each mixed process. There was no isolated startup comparison between A and B.

## Repeating the exact input without a window

[ReplayDraw](ReplayDraw.bend) plays the first 19 actions, applies Back and repeatedly draws the resulting session without feeding the completed frame into the next trial. Every trial starts with no cached lines. The reference pixel comparison runs after the final clock. No window or presentation call runs in this test.

Three fresh processes per backend each produced 256 draws, in Metal, CPU, CPU, Metal, Metal, CPU order. The first timed draws took 323, 439 and 124 ms on Metal, including 314, 430 and 114 ms in the final pixel stage. All three CPU first draws took 9 ms. They remain in the raw logs and all-draw totals. The table separates the following 255 draws per process.

| Draws 2–256 | [Metal](profiles/draw-back-metal.txt) | [CPU](profiles/draw-back-cpu.txt) |
| --- | ---: | ---: |
| Samples | 765 | 765 |
| Drawing mean / p95 / max, ms | 17.66 / 28 / 86 | 11.31 / 13 / 49 |
| Draws ≥50 ms | 9 | 0 |
| Cell building mean / max, ms | 7.24 / 66 | 5.54 / 34 |

The [86 ms draw](profiles/draw-back-metal.txt#L138) spent 3 ms on page glyphs, 5 ms on placement, 1 ms on the toolbar, **66 ms on cell building** and 11 ms generating pixels. A [73 ms draw](profiles/draw-back-metal.txt#L407) spent 49 ms building cells. Other spikes included expensive glyph work. The longest CPU repeat spent 34 of 49 ms building cells.

These are elapsed times on the host, including any scheduling or synchronization waits. They cannot isolate GPU execution or prove that Metal caused a delay. The [one-second presentation issue](../../PENDING.md) remains separate. The [cell-building experiment](BINNING.md) compares both builders on the same primitive list and checks full frames, startup, memory and visual output.

## Reproduce and verify

Use the [navigation setup](NAVIGATION.md#reproduce) and prepared Inter files. From the repository root, run the following commands.

```sh
for name in DrawCheck DrawBench ReplayDraw DrawReview; do
  bun ../bend/bend2/main.ts "experiments/navigation/$name.bend" -o "build/navigation/$name"
done
build/navigation/DrawCheck +RTS --gpu off -RTS
build/navigation/DrawCheck +RTS --gpu on -RTS
build/navigation/DrawReview > build/navigation/replayed-draw.txt
cmp build/navigation/replayed-draw.txt experiments/navigation/profiles/draw-summary.txt
build/navigation/DrawBench +RTS --gpu-build -RTS
for mode in reuse reload reload reuse; do
  /usr/bin/time -l build/navigation/DrawBench +RTS --gpu on -RTS "$mode"
done
build/navigation/ReplayDraw +RTS --gpu-build -RTS
for gpu in on off off on on off; do
  build/navigation/ReplayDraw +RTS --gpu "$gpu" -RTS
done
```

[DrawProfile](DrawProfile.bend) uses consecutive millisecond boundaries around the same drawing operations as the app. Page glyphs include visible-line selection and lookup. The toolbar includes its own lettering and icons. Composition includes paper, decorations and positioning, then `Bin.build` and `Frame.full` through frame assembly. A zero means the interval did not cross a clock tick.

[DrawBench](DrawBench.bend) prints mode, workers, opening ms and trace ms, then frame number, key, destination, setup/draw/present/events and glyphs/placement/toolbar/bins/pixels or a dash for controls. Append the normalized real/user/sys and maximum RSS lines from macOS time. Isolated rows contain repetition number, drawing ms and the same five stages. [DrawReview](DrawReview.bend) checks order, counts, route, timing sums and probe schedule before pooling.

All 88 comparison frames per backend and all 1,536 isolated redraws matched the reference pixels. The original navigation trace also replayed unchanged.
