# Opening and scrolling on macOS

The [first address edit follow-up](KEYS.md) measures the 0.7 change and repeats the opening and scrolling checks.

## Results for 0.6

The browser now draws pixels on the CPU using Bend's parallel frame renderer and reuses the unchanged toolbar during scrolling. Metal still presents the native window. The [JPEG optimization](JPEG.md) stays enabled. The original 405 ms pause did not recur in the final trials. A rare pause is still possible.

| Paired test | 0.5 | 0.6 |
| --- | ---: | ---: |
| First frame, median / max (8 openings each) | 553.5 / 1,291 ms | 306 / 592 ms |
| Immediate first edit, median | 26.5 ms | 33 ms |
| Native scroll, median / p95 / max (480 moves each) | 11 / 22 / 41 ms | 7 / 14 / 21 ms |
| Native scroll, drawing only | 10 / 20 / 40 ms | 7 / 12 / 20 ms |
| Native scroll, presentation and event check only | 1 / 2 / 18 ms | 1 / 2 / 6 ms |
| Native run, median CPU / peak RSS | 4.005 s / 142.8 MiB | 2.940 s / 108.0 MiB |
| Live downloads, offscreen, median / p95 / max (720 moves each) | 12 / 29 / 103 ms | 10 / 25 / 70 ms |
| Live moves ≥50 ms | 5 | 2 |
| Live run, median CPU / peak RSS | 11.31 s / 71.5 MiB | 9.025 s / 30.4 MiB |

Opening starts just before preparing fonts and ends after submitting the first frame and checking events. It excludes process and runtime startup. The first raster fell from 266 to 3 ms and presentation from 122 to 89.5 ms. Seven of eight paired openings improved. First-frame medians varied from 911.5 → 441.5 ms in the four `launch` pairs to 313.5 → 242.5 ms in the four later `native` pairs. We excluded an unpaired 412 ms opening interrupted by input before the edit.

**The immediate edit got slower.** The probe inserts “a” as soon as the first frame returns. Raster fell from 17 to 2 ms, but presentation and event checks rose from 4 to 28.5 ms. The median sum of both measured intervals fell from 588 to 339 ms. This does not establish human typing latency or the cause of the wait. The signed app's separate `smoke` test includes startup, four frames and exit. Across eight pairs its median wall time was 540 → 375 ms, CPU 335 → 205 ms and peak RSS 105.1 → 91.9 MiB. The first four pairs alone were 365 → 400 ms wall time.

Native scrolling replays the same two images in four alternating pairs. No native move reached 50 ms. The final live test uses two alternating pairs of 360 moves with the same optimized JPEG worker on both sides and no intermediate clocks. In the second pair p95 tied at 26 ms and the maximum rose from 45 to 70 ms. With both images already loaded, the pooled live results were 12 / 29 / 89 ms (467 moves) and 11 / 26 / 70 ms (464 moves). Only two moves per version received a JPEG, too few to estimate delivery latency.

## The 405 ms move

The [original trace](jpeg-scroll.tsv) records one elapsed time per move. Move 252 in the first 0.5 run had both images before and after scrolling. `Gallery.fetch` waits for the helper to exit before delivering the bitmap. This rules out a synchronous JPEG decode on that move. [ImageCheck.busy](ImageCheck.bend) ends at an offscreen pixel sample. There is no `Window.frame`, drawable or display wait in the original measurement. The six immediately preceding moves took 106, 109, 68, 40, 42 and 107 ms. Move 253 took 57 ms and move 254 took 12 ms. This was a cluster of slow moves. Its exact cause cannot be recovered from one elapsed time per move.

## How to read the measurements

[FrameTrace](FrameTrace.bend) uses the same Bend functions as [View](View.bend). The original renderer requests a Metal compute pass via `Frame.full`. The candidate calls the same parallel `Frame.node` directly with the same bounds, depth and background. Both still use the native Metal window for presentation. The first frame keeps the original bin builder. Subsequent 2× frames keep the single-pass builder. The JPEG code, helpers, cache policy and pixel limits are unchanged.

All trials use the same Mac and an 800 × 560 pt viewport at 2×. Timings are host milliseconds. The native clock stops on return from `Window.frame` and an event check. It cannot measure physical scanout. Scroll time starts after a 12 ms sleep. Each move alternates seven points up or down. Trace formatting and the sleep are outside the move. The final interval offscreen includes sampling a pixel and releasing the image. Runtime scheduling and cleanup can appear in any interval.

The tables report medians, nearest-rank p95 and maxima including stalls. RSS is per-process peak resident memory. CPU is user plus system time from macOS `/usr/bin/time -l`. Absolute timings vary between series. Compare within each paired workload.

## Why the first candidate changed

The original packed response is identical with the 0.4 and 0.5 JPEG workers. Four fresh pairs of the 160 × 120 HTTPS request measured 2,270 vs 615 ms of user CPU, 2,345 vs 640 ms total CPU and 22.9 vs 18.9 MiB peak worker RSS. All eight outputs matched the original 121,777 bytes. The 0.6 bundle uses the same signed helper as 0.5.

For diagnosis, both paths redrew the whole toolbar and included a clock between stages. Each `busy` run scrolled 360 times with live downloads. Each `replay` run scrolled 120 times with two saved images and no network. Each version ran three times live and four times from disk.

| Offscreen diagnostic | Median / p95 / max move, ms | Moves ≥50 ms | Median raster, ms |
| --- | ---: | ---: | ---: |
| Live, old helper + compute | 34 / 73 / 288 | 166 of 1,080 | 20 |
| Live, optimized helper + compute | 37 / 112 / 300 | 235 of 1,080 | 20 |
| Live, optimized helper + host | 11 / 20 / 57 | 2 of 1,080 | 2 |
| Replay, compute | 32 / 50 / 123 | 26 of 480 | 20 |
| Replay, host | 9 / 17 / 51 | 1 of 480 | 2 |

The 300 ms move (round 3, move 315) spent 148 ms overlaying bitmaps and 100 ms in the final interval. Another 225 ms move spent 165 ms building bins. The old helper also had a 288 ms move, including 107 ms in binning and 108 ms in raster. All three happened after both images arrived. These samples point to variable costs across rendering and runtime work. They do not isolate a specific scheduler, allocator or driver stall.

**The split measurements overstated the benefit.** Repeating the original `ImageCheck busy` driver with the 0.5 helper on both sides, four pairs with 1,440 moves per side, showed 21 / 80 / 369 ms on compute and 26 / 84 / 217 ms on the host. Median CPU rose from 16.21 s to 17.60 s. System load varied between series. We kept the original test as the decision point.

On the host, two opposite-order trials with 10, 4, 2 and 1 workers gave replay p95 of 59, 90, 66 and 84 ms respectively. The smaller pools used less CPU but had longer tails. Worker count stays at the runtime default. In 12 alternating text-only pairs, first raster medians were 26.5 → 25 ms plain and 27 → 25 ms with linked styles. Scroll p95 was 34 → 29 ms and 34 → 24 ms. Plain Back took 32 → 37 ms and the worst plain move rose from 60 to 90 ms. These text cases always redraw the toolbar.

The final path skips building and painting the controls when their inputs match. It takes the top 52 points from the previous frame returned by the window. Only tiles crossing that boundary need splitting. There is no second persistent screen cache. It repaints on resize, editing, a route or history change, or a change to the pressed or hovered target.

## Checks and reproduction

The gallery driver reloads the exact packed PNG and JPEG for replay. `check` compares every visible pixel of the first frame and first edit at 2×, then 16 scroll positions at 1× and 2× against the original renderer. Both checks passed with and without compute enabled. The live 1600 × 1120 PNG screenshot matched 0.5 byte for byte. The offline image, clipping, URL, CSS, history, delayed stylesheet and JPEG suites passed.

Use the [pinned macOS build](BROWSING.md#reproduce). From the repository root, keep the window visible and avoid typing, resizing or scrolling during a native test. Only `capture` and `busy` request images from httpbin.org. `capture` writes two tiles in the build directory. Check their hashes before comparing runs.

```sh
bun ../bend/bend2/main.ts experiments/web/FrameTrace.bend -o build/web/Trace
build/web/Trace +RTS --gpu-build -RTS
build/web/Trace +RTS --gpu off -RTS host capture
shasum -a 256 build/web/trace-*.tile
build/web/Trace +RTS --gpu on -RTS host check
build/web/Trace +RTS --gpu off -RTS host check
for workload in launch native replay busy; do
  /usr/bin/time -l build/web/Trace +RTS --gpu on -RTS compute "$workload"
  /usr/bin/time -l build/web/Trace +RTS --gpu off -RTS host "$workload"
done
```

- The JPEG tile SHA-256 was `02329c16752957f09ff91155bfa3bb1f6a2b7dbaac6b79cf69cc5f980931674c`. The PNG tile was `a2643a095c0a07a009d5c873962dbd9de4b91a360065b615bc2b5d9fef4d97f0`.
- For the uninstrumented comparison (`original`), build [ImageCheck](IMAGES.md#reproduce) at `44b6ac9` and at this revision. Use `busy` from the same working directory with the 0.5 helper for both. Use the earlier binary with Metal compute. For the first host-only prototype, use the original `ImageCheck` driver with the new `View`. For `final`, use this revision including toolbar reuse. The [worker-count runs](frame-workers.tsv) use the existing `--threads` runtime option for `Trace host replay` and `ImageCheck linked` in 10, 2, 4, 1 order and then the reverse. Use `plain` and `linked` for the [text measurements](frame-text.tsv).
- In [process samples](frame-runs.tsv), `old` uses the 0.4 helper from `04022a9` with the previous renderer, `compute` uses the 0.5 helper with the previous renderer and `host` uses the 0.5 helper with direct rasterization. For `jpeg`, run the worker alone with the [original request](JPEG.md) for `https://httpbin.org/image/jpeg`, 160 × 120 over white (16777215). For `smoke`, run the signed app executable with the single argument `smoke` outside the checkout.
- [Frame traces](frame-traces.tsv) group at most 24 consecutive samples per line with a vertical bar between samples. The first two numbers give image count before and after, or font and window setup times for `open`. The third gives total ms. In instrumented runs the remaining seven numbers split that total into setup, glyphs, drawing commands, binning, raster, bitmap overlay and final check. Setup on opening already includes font and window time. For `original` and `final` only the first three numbers are available. Native moves combine all drawing in the raster column to avoid extra measurement points. The native last column includes presentation and event checks.
- Paired workloads start with compute, host, host, compute in repeating blocks. The three live instrumented rounds rotate old / compute / host, compute / host / old and host / old / compute. No device or Android performance is inferred from these results.
