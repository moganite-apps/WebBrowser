# 03 · Following local links and going back

The native 2× window uses [single-pass binning after opening](OPENING.md). Launch with `original` to compare. The [Android check](ANDROID.md) exercises the same engine without a native window.

**Keep rebuilding the destination by default.** Retaining the previous layout saved about 2 ms of preparation on Back. The slower Back frames still took longer in that mode. The [drawing investigation](DRAWING.md) separates glyphs, toolbar and composition on the return to the index.

This [roadmap](../../vision.txt) experiment connects the [reader](../reader/STARTUP.md) to a local index and three stories. Run Caderno, click an underlined title or use Tab and Enter. Left and Right traverse history. The house opens the index. Scroll with a trackpad, arrows, Space, Page Up/Down or Home/End. Esc closes the window.

![The index with three links and native history controls](index.png)

[An open story](feira.png) · [Keyboard focus in a narrow window](narrow.png)

## Scope and checks

- [Pages](Pages.bend) accepts the reader's trusted UTF-8 fixture format plus a single anchor inside a paragraph, one block per line. Four known filenames map to typed destinations. Arbitrary paths, scripts and network resources are outside this experiment. The local location display is read-only.
- [Layout](Layout.bend) measures each fragment of a wrapped link. Pointer activation requires pressing and releasing on the same link. Tab reveals focused links. [History](History.bend) stores the destination, fractional scroll position and focus per visit. It keeps up to 64 other visits and clears the forward branch on a new visit.
- [Session](Session.bend) either rereads and lays out the destination or keeps one previous layout for the fixed, immutable assets. Width or scale changes discard the spare. Height changes clamp scrolling. Both modes use the reader's visible-line cache at 2×. No inactive window images or rasterized text are kept.
- The behavior follows a small subset of the HTML model for [links](https://html.spec.whatwg.org/multipage/links.html#links-created-by-a-and-area-elements) and [history traversal](https://html.spec.whatwg.org/multipage/browsing-the-web.html#restore-persisted-state). General HTML, URL resolution, origin policies and persistence across launches remain untested.
- [HistoryCheck](HistoryCheck.bend) and [SessionCheck](SessionCheck.bend) exercise branching, rejected destinations, pointer cancellation, wrapped links, restored positions and resize. [PaintCheck](PaintCheck.bend) compared 66 frames per backend at 800 × 560 pt (1× and 2×) and 371 × 413 pt (2×). CPU and Metal each showed zero differing pixels. Separate checks require visible keyboard focus and an enabled Back icon.

## Results · 15 December 2026

Apple M5, macOS 26.6.2, 24 GiB, ten workers, Metal, 800 × 560 pt at 2×. Each process opens the index, focuses the second link, then runs four [11-action cycles](Trace.bend) through the index, market and cinema. The first six complete processes give three per mode, with 132 measured frames each. The table includes 48 Back and 24 Forward actions per mode.

| Metric | Rebuild | Keep one layout |
| --- | ---: | ---: |
| Opening median / max, ms | 321 / 607 | 291 / 304 |
| Back preparation mean, ms | 3.44 | 1.48 |
| Back drawing mean, ms | 17.27 | 17.69 |
| Back presentation call mean, ms | 1.31 | 1.33 |
| Back total mean / p95 / max, ms | 23.19 / 40 / 43 | 21.83 / 46 / 88 |
| Forward total mean / p95, ms | 28.00 / 35 | 24.17 / 41 |
| New link mean, ms | 25.38 | 25.58 |
| Arrow scroll mean, ms | 18.00 | 18.25 |
| All frames mean / p95, ms | 23.65 / 37 | 22.30 / 35 |
| Frames ≥17 ms | 115 | 103 |
| Mean process CPU, s | 3.42 | 3.34 |
| Peak RSS, MiB | 115.17 | 115.86 |

The seventh complete run was an unpaired rebuild. Including it gives a 24.52 ms Back mean and 43 ms p95 for rebuild. [Raw records](profiles/standard.txt) and [replay](profiles/summary.txt) preserve all 308 measured frames. Four attempts stopped at the input guard, three during opening and one during playback. The planned eighth run did not complete. With this sample, the difference in opening time cannot be attributed to the spare, which is empty at startup.

The slowest Back frame spent 82 of 88 ms drawing. The [intermittent presentation stall](../../PENDING.md) remains open. Integer millisecond timings span window sizing, event dispatch, any file read and layout, drawing, the return of `Window.frame` and event checks. The opening interval runs from prepared font loading through the first submission. Runtime startup, GPU compilation and physical display latency fall outside that interval. This workload includes a different page and toolbar from the earlier scrolling test.

## Reproduce

Use Bend `4b23f675` and sibling `../UniiBots` at `290b7df` for Bend text, drawing, theme tokens, PNG output and Inter. Run from the WebBrowser root on macOS. All application code, scripted input, tests and replay logic are Bend.

```sh
mkdir -p build/reader build/navigation
bun ../bend/bend2/main.ts experiments/reader/Prepare.bend -o build/reader/Prepare
build/reader/Prepare
for name in HistoryCheck SessionCheck PaintCheck Bench Review main; do
  bun ../bend/bend2/main.ts "experiments/navigation/$name.bend" -o "build/navigation/$name"
done
build/navigation/HistoryCheck
build/navigation/SessionCheck
build/navigation/PaintCheck +RTS --gpu off -RTS
build/navigation/PaintCheck +RTS --gpu on -RTS
build/navigation/Review > build/navigation/replay.txt
cmp build/navigation/replay.txt experiments/navigation/profiles/summary.txt
build/navigation/main
```

Run `build/navigation/main reuse` for the optional layout cache or `build/navigation/main 1x` for a 1× window. To repeat the timing series, keep the window visible and avoid user input. Complete the final pair if possible.

```sh
build/navigation/Bench +RTS --gpu-build -RTS
for mode in reload reuse reuse reload reuse reload reload reuse; do
  /usr/bin/time -l build/navigation/Bench "$mode"
done
```

[Review](Review.bend) validates the seven saved runs in order. Each record has a header with mode, workers, opening ms and trace ms, then 44 setup/draw/present/events samples. The last two lines contain real/user/sys seconds and maximum resident set size in bytes from the macOS time utility, with spaces normalized.
