# Where the frame time goes

**Partial redraw saved painting time. Much of it became time waiting inside `Window.frame`.** The [first experiment](README.md) saw slower window runs with partial redraw. That ordering did not hold across 8,640 frames with the modes interleaved. Keep partial redraw for Sunset. A browser-wide choice needs a real page workload.

## Same-frame timing

Each row covers 1,440 frames. The first three timings are **means in ms per frame**, including stalls. Total also includes setup and event handling, averaging under 0.01 ms per frame. The last column uses the original comparison metric, the median of 12 block means.

| Scale | Mode | Draw | Window.frame | Total | Total p95 | Median block |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| 1× | Full | 6.30 | 5.04 | 11.33 | 25 | 8.50 |
| 1× | Partial | 1.55 | 6.88 | 8.43 | 10 | 8.33 |
| 1× | Reuse | <0.01 | 9.09 | 9.10 | 17 | 8.41 |
| 2× | Full | 14.38 | 1.94 | 16.32 | 21 | 17.01 |
| 2× | Partial | 4.17 | 10.09 | 14.27 | 18 | 16.67 |
| 2× | Reuse | <0.01 | 13.20 | 13.21 | 17 | 16.67 |

At 2×, full redraw spent 88% of the interval drawing. Partial redraw saved 10.20 ms there and spent an extra 8.15 ms in presentation. The mean improved by 2.04 ms. The median individual frame was 16 ms in both modes, and 8 ms in both at 1×. The fixed-image control resubmitted the same tree without the desktop idle sleep. Even that control alternated between runs near 8.3 and 16.7 ms per frame.

## What blocked

- **Ordinary frames.** On macOS, Bend `4b23f675` enables display sync and two drawables. It gets the next drawable, runs a Metal pass over the entire window, waits for completion and handles events. See `bend2/effs/window.c` lines 1101–1102 and 1445–1495. In a [separate 2× fixed-image sample](profiles/stack-counts.txt), 1,473 of 1,642 presentation-worker samples (89.7%) were in `nextDrawable`, waiting for a free buffer. Another 161 were in `waitUntilCompleted`. Stack samples show where the worker waited. They do not measure GPU execution time.
- **One-second pauses.** The paired runs had two, one in full 1× and one in partial 2×. The calls to `Window.frame` took 1,010 and 1,011 ms. Drawing took 5 and 6 ms. A [standalone partial run](profiles/partial-standalone-2x.txt) spent 1,105 ms in one call. A [standalone reuse run](profiles/reuse-standalone-2x.txt) also stalled for 1,018 and 1,013 ms. The pause can happen without repainting.
- **Why the earlier result moved.** A single extra second adds 8.33 ms/frame to a 120-frame block. In the [original logs](measurements.txt), batches above 1.2 seconds occurred in four of six partial runs and one of six full runs. Those logs cannot locate the delay within a batch. Full painting also had its own spikes in the new comparison, reaching 120 ms at 2×.

The local macOS SDK documents a one-second drawable timeout in `CAMetalLayer.h` lines 95–102 and 147–152. It fits the pauses. The [sampled run](profiles/observe-2x.txt) had no such pause, so the exact cause remains open. To confirm it, capture drawable acquisition time and whether the drawable was unavailable during a stall. `Window.frame` alone includes event pumping and synchronization and cannot report when a pixel reached the display.

## Protocol and replay

Apple M5, 24 GiB, macOS 26.6.2, 10 workers, Bend 2.0.41, 15 December 2026. One 800 × 500 point window per session. [Suite](Suite.bend) ran all six orders of full, partial and reuse in each session, then repeated with the order reversed in fresh windows. Session order was [1×](profiles/paired-1x.txt), [2×](profiles/paired-2x.txt), [reverse 2×](profiles/reverse-2x.txt), [reverse 1×](profiles/reverse-1x.txt). Frame cadence varied. Reversing order reduces bias but cannot control display refresh or system load.

[Profile](Profile.bend) warmed up for 24 frames per block, then recorded five [24-position traces](Trace.bend). Consecutive `IO.now` readings bracket setup, painting, `Window.frame` and event handling. Each raw token holds those four durations in ms. The clock has 1 ms resolution. Output waits until the window closes. Every block must sum to its elapsed time. [Review](Review.bend) verifies all 72 blocks and recomputes the [summary](profiles/summary.txt) from their individual samples. Percentiles use nearest rank. Standalone and OS diagnostics are excluded.

From the project root with the [same compiler](README.md#reproduce), run the offline checks and replay first.

```sh
mkdir -p build
bun ../bend/bend2/main.ts experiments/redraw/TimingCheck.bend
bun ../bend/bend2/main.ts experiments/redraw/ProfileCheck.bend -o build/profile-check
build/profile-check
bun ../bend/bend2/main.ts experiments/redraw/Review.bend -o build/review
build/review
```

For new measurements, keep the window visible at its initial size. The 2× runs require a 2× display. Each run closes automatically. Esc stops it.

```sh
bun ../bend/bend2/main.ts experiments/redraw/Profile.bend -o build/profile
bun ../bend/bend2/main.ts experiments/redraw/Suite.bend -o build/suite
build/profile reuse 2
build/suite 1 > build/paired-1x.txt
build/suite 2 > build/paired-2x.txt
build/suite 2 reverse > build/reverse-2x.txt
build/suite 1 reverse > build/reverse-1x.txt
build/review build
```

The separate [fixed-image diagnostic](Observe.bend) uses macOS `sample` only to inspect the Bend process. Its output stays outside the timing comparison.

```sh
bun ../bend/bend2/main.ts experiments/redraw/Observe.bend -o build/observe
build/observe > build/observe-2x.txt &
pid=$!
sleep 0.5
/usr/bin/sample "$pid" 5 2 -file build/observe.stacks
wait "$pid"
```
