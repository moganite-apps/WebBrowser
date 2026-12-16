# Continuous typing in the address bar

In the [previous native benchmark](METAL.md#native-results), four runs of 37 letters stalled on keys 15, 25, 17 and 32. The edits took 42, 43, 40 and 43 ms. Of those, 40, 41, 39 and 41 ms were inside `Window.frame`. This follow-up tests a possible trigger without opening a window. It cannot establish the new on-screen maximum or confirm the previous 5 ms first-key median.

## What changed

As the address grows, the image tree holds more detail. [View.tiles](View.bend) now merges four solid children of the same colour into one leaf, up to 16 × 16 physical pixels. It visits only freshly repainted tiles on the small edit path. Mixed colours, glyph edges and the caret keep their exact pixels. The change adds no persistent cache or startup work. [KeyCheck](KeyCheck.bend) counted 148,135 leaves after 37 letters against 157,444 in a fresh full redraw with identical pixels. It also checks continuous edits against full redraws at both scales and window sizes.

[Metal buffer sizing](METAL.md#what-triggered-the-second-mapping) depends on the high-water mark of the Bend heap. A 32 KiB increase exceeds the rounding slack of an initial 16 KiB-aligned mapping. The next frame may need a new buffer. The debugger runs below measure heap growth only. A native window has additional allocations and its own timing.

| First growth during drawing | Before | Compact tiles |
| --- | ---: | ---: |
| 37 letters, 8 processes each | 8/8, keys 20–35 | 0/8 |
| 48-character URL with accents, 8 each | 8/8, keys 19–36 | 0/8 |
| 106-character URL, 4 each | 4/4, keys 22–38 | 4/4, key 79 |

In all 40 runs the first input added 2 KiB before painting. No first draw increased the mark. With the long URL the text starts scrolling at key 79 and the parallel field pass takes over. Median growth after the first input through key 106 was 1,840 → 1,952 KiB. This measure tracks reserved heap space, separate from resident RAM.

## Windowless checks

[TypingTrace](TypingTrace.bend) runs the same input and drawing functions as the browser at 800 × 560 pt and 2×. Each key reuses the previous image and text runs. The final frame must match a full redraw pixel for pixel. [Timing runs](typing-runs.tsv) alternate which version runs first in 16 pairs per input. Each process starts fresh. Values are median / nearest-rank p95 / maximum in ms, with a 1 ms clock.

| Interval | Before | Compact tiles |
| --- | ---: | ---: |
| Setup and home draw, 48 runs | 17 / 23 / 27 | 18 / 23 / 30 |
| First input and draw, 48 | 1 / 1 / 1 | 1 / 1 / 1 |
| Edits before horizontal scrolling, 2,608 | 1 / 2 / 4 | 1 / 2 / 4 |
| Edits from key 79, 448 | 4 / 6 / 9 | 4 / 6 / 13 |
| Sum of 37 edits | 29 / 34 / 34 | 29 / 35 / 35 |
| Sum of 48 edits | 39 / 55 / 55 | 39 / 49 / 49 |
| Sum of 106 edits | 196 / 289 / 289 | 198.5 / 267 / 267 |

Median process CPU for 37, 48 and 106 characters respectively was 90 → 90, 100 → 100 and 400 → 405 ms. Median peak RSS was 16.47 → 15.97, 16.43 → 16.25 and 17.89 → 17.90 MiB. Process totals include the final pixel check. Per-key times exclude logging and verification.

Two discarded experiments extended compaction across the entire clipped field. In six pairs each, the median after overflow went from 4 to 6 ms with a serial pass (`wider`, Clip) and from 5 to 6 ms with additional filtering in bands (`split`, Bands). The latter series includes a 281 ms outlier in the Fold control. Both alternatives lowered median process CPU but slowed typical edits. Their samples are separate from the main `timing` series.

## Opening and scrolling

[Gallery replays](typing-replay.tsv) used [Replay](Replay.bend) with the offline checks linked into both builds. Each process opens the home model, inserts a letter, loads saved PNG and JPEG tiles and scrolls 120 times. The final scroll position, image revision and pixels are checked. Network, decoding, Metal and the 12 ms pacing sleep are outside the move clock.

| 16 pairs, median / p95 / max | Before | Compact tiles |
| --- | ---: | ---: |
| Home setup and draw, ms | 17 / 83 / 83 | 17 / 22 / 22 |
| Gallery load and draw, ms | 31.5 / 55 / 55 | 31 / 36 / 36 |
| Scroll input and draw, 1,920 per build, ms | 7 / 12 / 183 | 7 / 11 / 101 |
| Process CPU, ms | 2,670 / 2,810 / 2,810 | 2,645 / 2,780 / 2,780 |
| Peak RSS, MiB | 26.90 / 27.11 / 27.11 | 27.18 / 27.64 / 27.64 |

The first eight pairs had 31 → 101 ms maximum scroll time. In the next eight, starting in reverse order, it was 183 → 84 ms. Both runs are included. There were 26 → 18 moves over 16 ms. The page renderer is unchanged and these samples do not explain the long pauses. Median peak RSS was 0.28 MiB higher in this replay.

## Reproduce

Prepare the [pinned Bend compiler and fonts](BROWSING.md#reproduce). For the control, compile the same [TypingTrace](TypingTrace.bend) with [the earlier View](https://github.com/moganite-apps/WebBrowser/blob/ccc4b5b834734691a3c93b80848a3e598cb2b4a8/experiments/web/View.bend) in a separate copy. The [gallery instructions](METAL.md#windowless-replay) use `field` for both builds.

```sh
export BEND_LIB="$PWD/build/hub"
mkdir -p build/typing
bun ../bend/bend2/main.ts experiments/web/TypingTrace.bend -o build/typing/TypeCheck
/usr/bin/time -l build/typing/TypeCheck letters
/usr/bin/time -l build/typing/TypeCheck url
/usr/bin/time -l build/typing/TypeCheck long
```

[Heap samples](typing-heap.tsv) use separate debugger runs on Apple silicon. For this compiler revision, `x0` at `io_now_run` points to memory starting with the page counter `H_BUMP`. Each page holds 128 eight-byte words. Read three samples for home, then three per key (start, after input, after drawing). The first and last key columns are cumulative KiB above the home draw. Growth entries give key number, phase and increment. Exclude debugger time.

```sh
xcrun lldb -b -o "settings set target.disable-aslr false" \
  -o "breakpoint set -n io_now_run -G true -C 'memory read -fu -s4 -c1 \$x0'" \
  -o "run letters" -- build/typing/TypeCheck
```

Each timing row contains one process. `Before` is the previous renderer and `Fold` is the merged-tile version. Vertical bars separate edits or moves, with input and draw times separated by a space. A foreground comparison with [KeyTrace](KeyTrace.bend) in `field long` mode is still required to measure presentation and check the native first key.
