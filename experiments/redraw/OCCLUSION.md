# Does covering the window stall Metal?

**The [earlier one-second waits](RUNTIME.md) remain unexplained.** Across [25 new runs](profiles/visibility.txt), 16,344 acquisitions and 83 transitions to full coverage, the longest `nextDrawable` call took 31.662 ms in Bend and 32.776 ms in a separate AppKit/Metal control. No Bend defect was established. The runtime is unchanged.

Apple M5, macOS 26.6.2, 15 December 2026. The Bend target used [upstream 4b23f675](https://github.com/bendlang/bend/blob/4b23f675ed351e51e7ef3d532f0e48a5fbdd387c/bend2/effs/window.c#L1446-L1495) with temporary probes. The native target used the standard AppKit loop and a Metal clear pass. Both submitted one frame at a time at 1600 × 1000 pixels.

## What changed

Mean acquisition time in four matched runs, excluding startup and the first 50 ms after each visibility or key-window notification. The [front window](Occlusion.bend) kept focus while it alternately covered the target and exposed its right edge.

| Target | Drawable limit | Partly or fully visible | Covered |
| --- | ---: | ---: | ---: |
| [Bend](profiles/visibility.txt#L10) | 2 | 14.877 ms | 6.479 ms |
| [Native](profiles/visibility.txt#L49) | 2 | 15.831 ms | 7.473 ms |
| [Bend](profiles/visibility.txt#L17) | 3 | 14.817 ms | 6.442 ms |
| [Native](profiles/visibility.txt#L56) | 3 | 15.809 ms | 7.447 ms |

- The [edge-only run](profiles/visibility.txt#L32) lost focus and stayed visible. An opaque window in the same process produced 45 transitions with the target still key. The other 38 occurred with the target in the background.
- At each [AppKit visibility change](https://developer.apple.com/documentation/appkit/nswindow/occlusionstate-swift.struct), we selected the first acquisition to return at or after the notice. **62 of 83 were already in progress.** The previous GPU pass had finished before acquisition in all 83. The returned surface differed from the preceding frame's surface every time.
- All 74 available callbacks for those preceding frames reported [`presentedTime` of zero](https://developer.apple.com/documentation/metal/mtldrawable/presentedtime), consistent with skipped presentation. Nine transitions had callbacks disabled. [Core Animation](https://developer.apple.com/documentation/quartzcore/cametallayer) manages the drawable pool. Neither the callback nor the IOSurface usage flag tells us exactly when the layer can hand out a drawable.

For example, [frame 521](profiles/visibility.txt#L146) waited 30.449 ms. Frame 520 used surface 2 and its callback arrived 16.555 ms before frame 521 acquired surface 4. Timing the callback alone would miss more than half the wait.

## Did Bend hold on to the previous frame?

[Bend normally signals the main thread](profiles/visibility.txt#L113) inside the worker's autorelease pool. In 999 consecutive pairs the pool drained before the next acquisition, with at least 19 µs to spare. [Moving the signal after the drain](profiles/visibility.txt#L1) in a disposable build also produced zero overlaps in 1,070 pairs. Neither run reproduced the long stall. Ownership inside the compositor remains unobserved.

To attribute a one-second wait, capture one with these probes active and correlate the acquisition with a Metal System Trace over the same interval. The earlier logs lack those timestamps.

## Offline replay

Run at the project root with the [measured compiler](README.md#reproduce). The [archive](profiles/visibility-logs.tar.gz) contains only numeric event logs. No windows open.

```sh
mkdir -p build
bun ../bend/bend2/main.ts experiments/redraw/OcclusionCheck.bend
bun ../bend/bend2/main.ts experiments/redraw/VisibilityReview.bend -o build/visibility-review
dir=$(mktemp -d "$PWD/build/visibility.XXXXXX")
tar -xzf experiments/redraw/profiles/visibility-logs.tar.gz -C "$dir"
(cd "$dir" && ../visibility-review logs/*.log > result.txt)
cmp "$dir/result.txt" experiments/redraw/profiles/visibility.txt
```

[VisibilityReview.bend](VisibilityReview.bend) joins by frame ID. All times are integer microseconds relative to each run's clock. A dash marks a missing value.

| Row | Fields in order |
| --- | --- |
| `cover` | Notice, key flag, frame, call, return, wait, previous GPU end, previous callback, previous presentation time, previous and new local surface IDs |
| `summary` | Frames, peak wait, waits ≥ 1 s, callbacks, zero presentation times, covers, sampled starts after frame 3, samples with all three usage flags clear |
| `phase` | Visible count and mean wait, covered count and mean wait |
| `drain` | Signal after pool exit (1) or inside (0), adjacent pairs, overlaps, minimum nonnegative gap |
