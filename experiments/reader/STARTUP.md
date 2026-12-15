# Opening the local article at 2×

**Keep visible lines at 2× and prepare both bundled Inter faces at build time.** In the final comparison, opening fell from 190.5 to 133 ms and scrolling from 15.26 to 10.97 ms per frame. The [reader](Desktop.bend) still starts with fresh lines at 1× because earlier scroll results varied with run order. Press **C** to switch either way.

## Was the extra 14.5 ms caused by the line cache?

The [original run](profiles/standard2.txt) measured 207 vs 221.5 ms across four processes per mode. Holding the TrueType files constant, the cache changed median opening by **+3.5 ms**, **+2 ms** and **−6.5 ms** in the [16-launch baseline](profiles/startup-baseline.txt) and two balanced 18-launch series. The original penalty did not repeat. We cannot identify its cause from those four launches per mode.

[OpeningCheck](OpeningCheck.bend) also alternated the first draw of an empty line cache and a fresh draw on the same page. Mean time across 48 pairs went from 13.96 to 13.13 ms on [CPU](profiles/pairs-cpu.txt) and 18.42 to 17.46 ms with [Metal](profiles/pairs-metal.txt). Pixels matched in every pair. Loading both fonts concurrently gave no consistent benefit in 12 pairs per backend.

## Final comparison

Apple M5, 24 GiB, macOS 26.6.2, 10 workers, 800 × 560 pt, 1600 × 1120 px. Each of the six permutations of the three modes ran once, in separate processes. Each process scrolled [32 times](Trace.bend) immediately after opening. All 192 scroll frames per mode count, including the first movement and slow frames.

| Metric | Fresh, TTF | Cached, TTF | Cached, prepared |
| --- | ---: | ---: | ---: |
| Opening median / max, ms | 190.5 / 204 | 184 / 362 | 133 / 169 |
| Font loading median, ms | 49 | 46.5 | 6 |
| First draw median, ms | 15 | 15 | 13 |
| First scroll median / max, ms | 14 / 21 | 10 / 10 | 9 / 11 |
| Scroll mean / p95 / max, ms | 15.26 / 21 / 33 | 11.07 / 15 / 31 | 10.97 / 15 / 29 |
| Scroll frames ≥17 ms | 39 | 8 | 6 |
| Median process CPU, s | 2.265 | 1.355 | 1.295 |
| Peak RSS, MiB | 116.75 | 116.73 | 116.36 |

[Raw launches](profiles/startup-streamed.txt) · [Phase totals and percentiles](profiles/startup-summary.txt)

[Startup](Startup.bend) times article loading, fonts, layout, window creation and scale, drawing, then the first `Window.frame` through the event check. This excludes runtime startup, Metal pipeline compilation and physical display latency. Measurements use integer milliseconds. Phase medians need not sum to the median opening. CPU covers user plus system time for the entire process. RSS is the largest peak across launches.

The first process of each series spent 279, 226 and 224 ms respectively in the last opening phase, each time in a different mode. All three remain in the data. The [intermittent one-second stall](../../PENDING.md) is still open. These results apply to one local article on one Mac.

## Costs and checks

The [first prepared version](profiles/startup-balanced.txt) read each file in one buffer. It reached 119.83 MiB peak RSS vs 116.09 MiB fresh and had a 39 ms first scroll. [FontPack](FontPack.bend) now decodes 8 KiB at a time, carrying at most 24 incomplete bytes. The extra two resources total 390,911 bytes. Regenerate them when fonts or the glyph map change. The reader falls back to the original TTF per face on missing or invalid data. The benchmark rejects missing packs in `ready` mode.

[Prepare](Prepare.bend) checks exact metrics and outlines after decoding, wrong font slots, truncation, checksum failure and fallback. [PackedCheck](PackedCheck.bend) compared 78 frames against fresh TTF rendering on each backend, including the opening frame, narrow reflow and missing resources. All pixels matched.

## Reproduce

Use Bend `4b23f675` (2.0.41) and sibling `../UniiBots` at `290b7df` for its Bend font and drawing modules and licensed Inter files. Run from the WebBrowser root on macOS. The prepared files stay in the build directory.

```sh
mkdir -p build/reader
for name in Prepare PackedCheck DesktopCheck OpeningCheck Startup StartupReview main; do
  bun ../bend/bend2/main.ts "experiments/reader/$name.bend" -o "build/reader/$name"
done
build/reader/Prepare
build/reader/PackedCheck +RTS --gpu off -RTS
build/reader/PackedCheck +RTS --gpu on -RTS
build/reader/DesktopCheck
build/reader/StartupReview > build/reader/replay-startup.txt
cmp build/reader/replay-startup.txt experiments/reader/profiles/startup-summary.txt
build/reader/main
```

For new measurements, keep the window visible and avoid input. Run `OpeningCheck` once per backend with the flags above. Each pair lists the order followed by A and B timings in fixed column order. A loads sequentially or paints fresh. B loads concurrently or keeps lines.

```sh
build/reader/Startup +RTS --gpu-build -RTS
for mode in cache ready fresh fresh ready cache ready fresh cache cache fresh ready fresh cache ready ready cache fresh; do
  /usr/bin/time -l build/reader/Startup "$mode"
done
```

Each four-line record contains mode, workers, opening total, six phases and scroll total on line one, then 32 setup/draw/present/events samples. Keep the real/user/sys and maximum resident set size lines from `time` with whitespace normalized. [StartupReview](StartupReview.bend) checks order, counts, phase sums and trace totals before pooling.
