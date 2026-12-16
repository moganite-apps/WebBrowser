# The first keystroke and Metal

The [continuous typing follow-up](TYPING.md) investigates the later 40–43 ms stalls using windowless replays.

This follows [the first edit trace](COSTS.md#the-26-ms-first-edit). The native window and its default worker count, the 16 ms idle interval and the page renderer are unchanged. No frame is sent just to warm up Metal.

## What triggered the second mapping

In [Bend 48afbdd3](https://github.com/bendlang/bend/blob/48afbdd350767bbe9ca69c0ee21efcd7d8ff11f1/bend2/effs/window.c#L1493-L1557), the host renderer exposes a prefix of Bend memory to Metal. The first window buffer covers the current high-water mark rounded to 16 KiB. When that prefix grows, the next buffer normally covers twice the previous length. Even temporary allocations can raise the high-water mark. Releasing the result does not lower it.

[Buffer sizes](metal-buffers.tsv) came from separate LLDB runs. In four immediate edits of the original field, the required prefix grew by 32, 96, 128 or 256 KiB. Each time Metal mapped about 800 MiB instead of 400 MiB. These are shared address ranges. No 400 MiB copy or equivalent increase in resident RAM was observed. Resubmitting the original image held the size steady. Drawing and discarding the edit before submitting the original still grew the prefix by 480 KiB. A pause or idle submission did not avoid growth.

The [previous samples](COSTS.md) placed most of the worker wait in `waitUntilCompleted`. Buffer growth is a likely contributor to the slow path. They do not time the driver separately or show that every slow frame has that cause. The separate occlusion stall remains open.

## What changed

[View.edit](View.bend) handles small changes at the end of a fully visible address. It keeps the common prefix, includes the old and new caret and ink extents, and repaints intersecting 16 px tiles in sequence. It advances over skipped glyphs with the same fractional positions as the full renderer. Selection, cursor motion, clipped text and large changes retain the parallel field pass. There is no persistent cache. [KeyCheck](KeyCheck.bend) compares the pixels to a full redraw at 1× and 2× in 381 × 297 and 800 × 560 pt windows, including continuous typing, accented characters, deletion, restoration of the placeholder and a long paste.

In one final debugger pair, the parallel path grew by 32 KiB and mapped a second buffer. The small edit reused the original mapping. This does not guarantee reuse on every run. The `start` series uses the [original StartTrace](https://github.com/moganite-apps/WebBrowser/blob/20bcbe48b7a19be4c57c94976926a40c832275e4/experiments/web/StartTrace.bend) field path. The `edit` series uses the two modes of [KeyTrace](KeyTrace.bend). Only completed processes are included. To inspect a fresh build, locate the rounded length comparison in `window_frame` and observe both lengths and the argument to `newBufferWithBytesNoCopy:length:options:deallocator:` at each submission. Offsets depend on the binary. Debugger time is excluded throughout.

## Native results

[52 runs](metal-keys.tsv), with each renderer first in half the pairs, on one Mac at 800 × 560 pt and 2×. Both modes use the same executable. Each fresh process sends synthetic key down, text and key up through the event batch. The edit clock includes input, drawing, `Window.frame` and event validation. It excludes the preceding gap, hardware input and physical display scanout. Values are median / nearest-rank p95 / maximum in ms.

| Interval | Previous parallel field | Small edits |
| --- | ---: | ---: |
| Startup through first frame, 26 per path | 286.5 / 509 / 740 | 270.5 / 533 / 616 |
| First edit, 26 | 32 / 56 / 63 | 5 / 22 / 38 |
| Window.frame within that edit | 31 / 43 / 55 | 4 / 21 / 37 |
| Later edits, 216 | 10 / 16 / 35 | 9 / 12 / 43 |
| All edits, 242 | 10 / 34 / 63 | 9 / 13 / 43 |

The first edit improved in 23 pairs, tied in two and took 1 ms longer in one. Peak RSS medians were 92.39 and 92.31 MiB. Startup uses the same path before either edit. Its p95 rose by 24 ms with only 26 observations. Keep the slow launches in view. The clocks start before loading fonts, after process entry.

**A stall can occur later.** Across all edits, 30 → 8 exceeded 16 ms. In each of the four 37-character trials, one later edit took 40–43 ms, at positions 15, 25, 17 and 32. The long runs took 380 → 373 ms of median total editing time and 730 → 475 ms of median process CPU. The timing data alone cannot assign those four stalls to a specific driver operation. This change reduces the frequency and cost of slow edits overall. It does not eliminate heap growth.

The first four numbers after RSS are setup, draw, presentation and event checks for the opening frame. Each subsequent edit is gap, input, draw, presentation and event checks. A vertical bar separates edits. `now` and `long` edit immediately, `one` waits one idle frame and `warm` waits eight. Later edits have three intervening idle frames. Process CPU is user plus system time from macOS `/usr/bin/time -l`. The native series includes no gallery moves.

## Windowless replay

Use [Replay](Replay.bend) for routine comparisons while the desktop is in use. It never calls `Window.open`. It draws the home screen, inserts one character in the model, switches to a captured PNG/JPEG gallery and replays 120 alternating seven-point moves. It checks the final scroll position, image revision and every visible pixel of the last frame against a full redraw. Use the [pinned compiler and fonts](BROWSING.md#reproduce) and [saved image tiles](FRAMES.md#checks-and-reproduction).

```sh
export BEND_LIB="$PWD/build/hub"
mkdir -p build/metal
bun ../bend/bend2/main.ts experiments/web/KeyCheck.bend -o build/metal/KeyCheck
bun ../bend/bend2/main.ts experiments/web/Replay.bend -o build/metal/ReplayCheck
build/metal/KeyCheck
/usr/bin/time -l build/metal/ReplayCheck parallel
/usr/bin/time -l build/metal/ReplayCheck field
```

[Replay runs](metal-replay.tsv) use the same executable with the offline checks linked for both paths. The first three rows per process in the program output are setup and draw times for home, edit and gallery. Each move records input and draw times separated by a space. The 12 ms pacing sleep and final pixel check are outside the move clocks. Process CPU and peak RSS include the check. These runs measure host work with saved files, excluding download, decode and Metal. Do not compare their absolute memory figures with the native series.

| Windowless replay, median / p95 / max | Parallel | Small edits |
| --- | ---: | ---: |
| Home setup and draw, ms | 16 / 21 / 21 | 17 / 26 / 26 |
| Gallery load and draw, ms | 30.5 / 35 / 35 | 31 / 47 / 47 |
| Scroll input and draw, ms | 6 / 10 / 65 | 6 / 11 / 37 |
| Process CPU, ms | 2325 / 2690 / 2690 | 2320 / 2650 / 2650 |
| Peak RSS, MiB | 27.06 / 27.56 / 27.56 | 27.17 / 27.45 / 27.45 |

The first eight pairs had a scroll p95 of 11 → 12 ms. Eight more pairs reversed the starting order and measured 9 → 8 ms. Across both sets, input plus draw increased by 1 ms at p95 while draw alone measured 10 ms at p95 on both paths. The table includes all 1,920 moves per path. Both paths run the same page renderer. Native scroll presentation and the first gallery submission after editing still need a separate foreground check.

For a presentation measurement, [KeyTrace](KeyTrace.bend) still requires a real window. Every launch activates the app on macOS and takes keyboard focus. Run one case at a time when the desktop is available. Use `parallel` for the earlier renderer or `field` for the current one with `now`, `one`, `warm`, `long` or `scroll`. The last case reports the first gallery frame separately before the 120 moves.
