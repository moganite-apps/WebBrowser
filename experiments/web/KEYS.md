# The first address edit on macOS

For the current renderer, see [Metal buffer growth and the first keystroke](METAL.md). Start with [windowless replay](METAL.md#windowless-replay) on a desktop in use. The native comparisons below describe the earlier full-width field pass.

The [33 ms sample](FRAMES.md) was the median of eight simulated edits immediately after opening. It was timed from insertion through the return from `Window.frame`, including the event check. It did not measure hardware key latency, time waiting for the app to poll input or physical scanout. There is no deliberate delay before handling a delivered key.

[KeyTrace](KeyTrace.bend) now sends Key down, Text and Key up for “a” through the browser’s [event batch](main.bend). It separates input and validation, drawing, `Window.frame` and checking returned events. The first line is printed only after the edit. `now` and `scroll` both edit immediately. `one` and `warm` pass through one or eight normal idle submissions first. `gap` sleeps for 64 ms without presenting. The recorded gap is outside the edit. Each process opens a fresh 800 × 560 pt window at 2×.

## What changed

The browser keeps the last image returned by the window. During an address edit it [repaints the field](View.bend) with the same primitives and UniiBot’s 16 px tiles. The page, decoded images and navigation buttons stay in place. A resize, mode change, changed error banner, document update, scroll, focus change or image revision invalidates this path. No additional frame cache or wake-up was added. Opening and scrolling retain the existing rendering paths.

## Decision

Keep the field update. In the final series it reduced all 12 immediate first edits, kept the same scroll p95 and reduced CPU while typing. The gain after idle frames was smaller. The presentation delay is still open.

| Final series on one Mac | Full redraw | Field only |
| --- | ---: | ---: |
| Immediate first edit, median / p95 / max, 12 pairs | 19 / 20 / 20 ms | 9.5 / 19 / 19 ms |
| Immediate draw alone, median | 3 ms | 1 ms |
| First frame plus immediate edit, median | 162.5 ms | 159 ms |
| First edit after 1 idle frame, median, 4 pairs | 17 ms | 15.5 ms |
| First edit after 8 idle frames, median, 6 pairs | 18.5 ms | 18.5 ms |
| All first edits including gaps, median / p95 / max, 24 pairs | 19 / 22 / 28 ms | 17 / 25 / 28 ms |
| Next 72 edits per path, median / p95 / max | 8.5 / 12 / 12 ms | 9 / 11 / 18 ms |
| Whole 13-key run, median CPU / peak RSS | 480 ms / 102.7 MiB | 295 ms / 92.9 MiB |
| Native scroll, 480 moves per path, median / p95 / max | 6 / 10 / 16 ms | 6 / 10 / 13 ms |
| Whole scroll run, median CPU / peak RSS | 2,285 ms / 108.1 MiB | 2,290 ms / 107.9 MiB |

Six immediate field edits finished in 2–3 ms and six in 16–19 ms. The median lies between those groups. After a pause the drawing still costs less, but the window can absorb that saving. For the next 72 edits, drawing decreased from 4.5 to 1 ms and presentation increased from 2 to 7.5 ms. Median total time spent handling all 13 edits per run was 120.5 → 118.5 ms, excluding gaps. The p95 values use nearest rank. Small groups describe these runs only.

**Opening.** Both paths use the same code through the first frame. Across 24 pairs that interval measured 145 → 152.5 ms, including font and window setup. Its median drawing time was 6 ms on both sides. In a separate 16-pair comparison of the actual apps, median time from start through exit was 210 ms for both, CPU 130 → 125 ms and peak RSS 92.2 → 92.1 MiB. The first 0.7 process took 650 ms. Its next 15 took at most 220 ms. The 0.6 maximum was 250 ms. The spike is included and unexplained. A start-through-exit time does not identify when the window became visible.

## Isolating the wait

Four `repeat` controls processed the same input and resubmitted the original image with no drawing. Their median was 2.5 ms. Four `hold` controls first drew the new frame, discarded it and submitted the original image. Their median was 19 ms, including 16 ms inside `Window.frame`. New pixels on screen were unnecessary to trigger the wait. A 64 ms pause alone did not remove it.

The [pinned runtime](https://github.com/bendlang/bend/blob/48afbdd350767bbe9ca69c0ee21efcd7d8ff11f1/bend2/effs/window.c) can grow the Metal buffer that covers Bend memory after allocations. Its frame call also waits for the native command buffer and handles events. The controls are consistent with work caused by rendering. They do not identify a specific allocation, drawable or driver delay. No runtime, thread count or idle cadence was changed.

The earlier series are preserved separately. System load changed substantially between series. Compare paths inside each series, especially when comparing with the previous 33 ms result.

- `matrix` compared redrawing the whole toolbar (`bar`) with a full frame or a repeat at different idle intervals. Even with eight idle frames the toolbar alone took 37.5 ms. A pilot interrupted by external input before completing its first group is outside the balanced runs.
- `strip` added the discarded redraw and tested clipping to the field with the original toolbar commands. `fast` also switched the opening bin builder. `small` compared a serial tile walker with the parallel field pass. Neither alternative justified changing the opening path or maintaining a separate walker.
- `final` uses the shipped field commands and calls the app update function, with the new branch disabled for `full`. Only this series is used for the comparison table. The two scroll paths replay the same saved PNG and JPEG with alternating seven-point moves.
- `bounds` further limited the right edge using the wider of the old and new labels. Both the single-pass (`tight`) and original (`normal`) bin builders sometimes moved the delay to later keys. Their follow-up p95 was 18 and 16 ms versus 11 ms for the field. Neither variant ships.

[KeyCheck](KeyCheck.bend) matched full redraws pixel for pixel at 800 × 560 and 381 × 297 pt, at both 1× and 2×. It covers placeholder replacement and restoration, selection, accented input, a long paste, cursor motion and a page with images. It checks invalidation for errors, page mode, image revisions and scrolling. The offline image, CSS, URL, layout, history and delayed stylesheet checks also passed.

## Reproduce

Use the [pinned build and fonts](BROWSING.md#reproduce) and the [two captured image tiles](FRAMES.md#checks-and-reproduction) for `scroll`. Other cases run offline without the tiles. Keep the test window visible without typing, resizing or scrolling. Timing is in whole milliseconds. A zero can mean less than a millisecond.

```sh
export BEND_LIB="$PWD/build/hub"
bun ../bend/bend2/main.ts experiments/web/KeyCheck.bend -o build/web/KeyCheck
bun ../bend/bend2/main.ts experiments/web/KeyTrace.bend -o build/web/KeyTrace
build/web/KeyCheck
for timing in now one warm gap scroll; do
  for path in full field field full; do
    /usr/bin/time -l build/web/KeyTrace "$path" "$timing"
  done
done
build/web/KeyTrace repeat now
build/web/KeyTrace hold now
```

[Raw runs](key-traces.tsv) preserve launch order per series. Each opening and edit has four intervals in ms for setup, drawing, presentation and event checks. The opening clock starts before font loading. Setup includes window creation. Later keys in `warm` include the preceding gap as a fifth number at the **start** of each group. The 120 moves in `scroll` have four intervals each and exclude the 12 ms sleep. Groups are separated by `|`. CPU is user plus system time and RSS is peak resident memory from macOS `/usr/bin/time -l`. [App runs](key-apps.tsv) use the signed 0.6 and 0.7 executables with the `smoke` argument outside the checkout. Each opens, submits four frames and exits.
