# Building the cell tree in one pass

**Keep the original renderer by default.** Run `Caderno bins` to try the new builder after the first frame. It cut the cost of building cells by 51% with Metal enabled and improved full-frame time. Two slow openings and a slightly higher peak RSS warrant a separate startup test before a default change.

## What changed

[Draw.Bin.build](DRAWING.md) scans each parent list four times to filter its children. [Bins.partition](Bins.bend) walks it once. It distributes each 4 × 4 glyph block to every quadrant it touches, preserving front-to-back order. Other shapes use the original rectangle filter on one primitive at a time. The rasterizer, 64 px leaves, text cache and session state stay the same. No tree survives the frame.

[BinProbe](BinProbe.bend) reconstructs the input to frame 20, the Back from the market to the index. Each process alternates AB and BA on one immutable display list for 128 pairs. The clock covers tree construction only. Rasterization and the visible-pixel check follow it. Two processes per backend ran in CPU, Metal, Metal, CPU order.

| Builder time in ms, 256 samples each | Original mean / p95 | Single pass mean / p95 |
| --- | ---: | ---: |
| [CPU](profiles/bins-cpu.txt) | 5.11 / 8 | 2.19 / 3 |
| [Metal enabled](profiles/bins-metal.txt) | 6.71 / 11 | 3.27 / 6 |

These are host elapsed times. All 1,024 renders matched the reference. [DrawCheck](DrawCheck.bend) also compared five opening images, 110 navigation frames and four boundary cases on each backend with zero differing pixels. Cases include 1× and 2×, narrow and maximum windows, overlapping translucent glyphs, shadows and empty clips.

## Does the whole window benefit?

[Default navigation, 16 processes](profiles/bins-hybrid.txt), alternating ABBA BAAB then BAAB ABBA. A uses the original builder throughout. B uses it on opening, then switches to a single pass. Both rebuild layouts. Each process rendered the same 44 actions on an 800 × 560 pt window at 2× with Metal and ten workers. The [summary](profiles/bins-summary.txt#L67) includes every completed frame.

| Metric | Original | After opening |
| --- | ---: | ---: |
| Return to index, mean draw / whole frame (ms) | 11.38 / 15.88 | 7.88 / 12.59 |
| All Back actions, mean / p95 (ms) | 19.71 / 27 | 16.12 / 20 |
| All frames, mean / p95 / max (ms) | 19.94 / 27 / 68 | 16.89 / 22 / 56 |
| Frames ≥17 ms / ≥50 ms, out of 352 | 244 / 3 | 212 / 3 |
| Scroll p95 (ms) | 17 | 19 |
| Mean presentation call (ms) | 1.47 | 2.41 |
| Opening median / mean / max (ms) | 237.5 / 237.9 / 284 | 235.5 / 282.9 / 477 |
| Mean process CPU (s) | 3.19 | 2.92 |
| Median / maximum peak RSS (MiB) | 115.12 / 115.72 | 115.20 / 116.11 |

The 450 and 477 ms openings began a resumed sequence and a fresh block. Both paths used the original first-frame builder. The sample cannot establish the cause. Opening runs from font loading through the first `Window.frame` return. It excludes process launch, shader compilation and the following focus change. A follow-up should measure that first interaction and separate cold launches from consecutive ones.

With [layout reuse](profiles/bins-hybrid-reuse.txt), four processes per path, the same return drew in 7.81 ms versus 10.31 ms. Its whole frame averaged 14.81 ms versus 14.63 ms. Presentation absorbed the saving. Across all actions p95 fell from 24 to 21 ms, but median opening rose from 209.5 to 218.5 ms. The original 82 ms draw has no internal timestamps.

## Controls and reproduction

- Switching on the first frame too increased median opening by 2 ms for [reload](profiles/bins-window.txt) and 10.5 ms for [reuse](profiles/bins-reuse.txt), eight processes per path and mode. The slowest candidate draw reached 69 ms. One reload and two reuse attempts were interrupted by input. One further attempt stopped at focus in the after-opening comparison. Interrupted processes produced no complete trace.
- [Exploratory runs](profiles/bins-pilots.txt) are separate. Lines 1–40 try parallel filtering at all levels (`after`, about 18% more CPU), 41–60 at the root only (`root`), and 61–100 an earlier single-pass implementation. Two initial opening attempts stopped at the input guard. The [1,010 ms presentation wait](profiles/bins-pilots.txt#L73) followed a 10 ms draw. The [visibility issue](../../PENDING.md) stays open.
- Use the [navigation setup](NAVIGATION.md#reproduce). The original control was built at `bb50c62`. Timed variants used separate builds before the command-line switch was added. The same three paths are now selectable in one benchmark. The interactive default and existing profiling commands keep the original path.

```sh
for name in main Bench DrawCheck BinProbe BinReview; do
  bun ../bend/bend2/main.ts "experiments/navigation/$name.bend" -o "build/navigation/$name"
done
for name in Bench DrawCheck BinProbe; do
  "build/navigation/$name" +RTS --gpu-build -RTS
done
for gpu in off on; do
  build/navigation/DrawCheck +RTS --gpu "$gpu" -RTS
  build/navigation/BinProbe +RTS --gpu "$gpu" -RTS
done
build/navigation/BinReview > build/navigation/bins-summary.txt
cmp build/navigation/bins-summary.txt experiments/navigation/profiles/bins-summary.txt
/usr/bin/time -l build/navigation/Bench +RTS --gpu on -RTS reload
/usr/bin/time -l build/navigation/Bench +RTS --gpu on -RTS reload bins
/usr/bin/time -l build/navigation/Bench +RTS --gpu on -RTS reload single
build/navigation/main bins
```

Replace `reload` with `reuse` for the spare layout. Window records contain the variant (`before`, `hybrid` or `single`), the two benchmark lines, then real/user/sys and maximum RSS from macOS time with whitespace normalized. [BinReview](BinReview.bend) checks launch order, counts, elapsed sums and isolated summaries.
