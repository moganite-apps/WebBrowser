# Images in the macOS reader

Open [PNG at W3C](https://www.w3.org/Graphics/PNG/). Try a linked image, go Back, then scroll. Static HTML can now display small PNG, JPEG and [static SVG](SVG.md) images served by its own origin. The text should remain readable during a slow transfer or a failed decode.

See [scrolling pages with images](PHOTO-SCROLL.md) for the 0.10.5 renderer, visual checks and memory measurements.

## Work and memory

- [The reader](ImageSource.bend) resolves `img src` against the document base and checks the result against the final page origin. It keeps alt text and handles a single image inside a link. Hidden elements, zero dimensions, explicit 1 × 1 trackers and common unsupported extensions do not create requests.
- [Layout](WebLayout.bend) reserves a block up to 384 × 256 logical pixels for ordinary photos. [CSS backgrounds](BACKGROUNDS.md) can [preserve the intrinsic ratio](ASPECT.md) and may be wider within the same 98,304-pixel limit. [Positioned backgrounds](UNDERLAY.md) share this cache and paint behind the text. It uses HTML dimensions when present, with a 160 × 90 default and a width constraint from the column. Loading a bitmap leaves link boxes, text lines and scroll position in place. A separate CSS update can still change layout.
- [The active page](Gallery.bend) schedules one visible request at a time after the first frame. Results are polled without waiting. Editing pauses polling. Leaving the page detaches the result, even on reload. A detached process may run to its deadline. Back restores the document and requests visible images again.
- The cache key includes URL, destination dimensions and background. It holds at most 12 entries and 262,144 logical pixels of successful results, dropping offscreen entries when space runs out. Failed requests count as entries to suppress retries. A full viewport can exhaust the budget. These are pixel counts, not a bound on process memory. Decoded tiles, trees, transfer strings, the compositor and worker processes have separate costs.
- [Imagens](PhotoFetch.bend) checks scheme, host and port on input and on at most two redirects. No cookies or referrer. It accepts HTTP 200 with `image/png`, `image/jpeg` or `image/svg+xml`. The worker requests identity encoding, caps the streamed body at 256 KiB for bitmaps and 24 KiB for SVG, and uses a 2.5 s HTTP timeout and an 8 s process deadline. Process separation is not a security sandbox.
- [The bitmap codec](PhotoCodec.bend) reads dimensions before decoding. Maximum side 1,024 pixels, maximum area 262,144 pixels. The pinned Gralha [PNG](https://hub.bend-lang.com/0x0991d016599aa987991ea598de6d2a81) and [JPEG](https://hub.bend-lang.com/0x9fc02d2d396c1f8a4b0d87b5fba17c5f) packages keep both decoders in Bend and expose pixel data without a platform image API. The helper fits the result to the reserved space with nearest-neighbor sampling at logical resolution, flattens transparency over the background and collapses uniform tiles. The [compositor](Blit.bend) aligns the received tree once in the background task. It shares aligned subtrees directly and stitches adjacent rows for small scroll offsets. It keeps one aligned copy per cache entry.

Still open are responsive sources, repeated and layered backgrounds, intrinsic sizing, other formats, cross-origin CDNs and large photos. The current sampling can soften or alias fine detail. A phone with 3 GB of RAM remains a separate validation target.

## Reproduce

Follow the [native build](BROWSING.md#reproduce). Keep `Imagens` beside `Rede` in both the build and app bundle. Run from the checkout root. The last three commands need the network.

```sh
bun ../bend/bend2/main.ts experiments/web/PhotoCheck.bend -o build/web/PhotoCheck
bun ../bend/bend2/main.ts experiments/web/BlitCheck.bend -o build/web/BlitCheck
bun ../bend/bend2/main.ts experiments/web/ImageCheck.bend -o build/web/ImageCheck
build/web/PhotoCheck
build/web/BlitCheck
build/web/ImageCheck
for mode in plain linked blank tiles; do
  /usr/bin/time -l build/web/ImageCheck "$mode"
done
build/web/ImageCheck live
build/web/ImageCheck site
build/web/ImageCheck busy
```

See the [frame comparison](FRAMES.md) for the current renderer and the control that redraws the toolbar on every move.

## Measurements on this Mac

Metal, 800 × 560 points at 2×. [Raw samples](image-runs.tsv) include stalls. Timings use milliseconds, medians and nearest-rank p95. Only the app smoke test includes native presentation and close. RSS is peak resident memory for the measured process, not a sum across the window and helpers.

- **Engine.** Use the unchanged [StyleBench](StyleBench.bend) on `61f0675` and this revision, with `plain` and `linked` in 24 alternating pairs each. Both fixtures contain 48 paragraphs without images. Measure parsing through the first raster, 16 steps of 64 points and Back. This isolates overhead on existing pages. Compare identical drivers because the larger image test binary includes other regression suites.
- **Visible images.** Use `blank` and `tiles` on the same document. Both reserve exactly the same boxes and draw alt text first. Add high-frequency 112 × 112 and 240 × 178 test patterns before scrolling in `tiles`. The first six moves still intersect a bitmap. In the initial 12 pairs these moves cost 11 ms with placeholders and 15 ms with tiles. This included preparing the fixture in the first step. The final 24 pairs time only scrolling, with alignment already performed as it would be on the background task. Each pair reverses the order, with the starting order inverted after 12 pairs.
- **Live.** `live` uses a local HTML fixture and real PNG and JPEG endpoints at httpbin.org. First raster took 12 ms. Both responses were processed by 4,116 ms including network time. The final screenshot matched the initial implementation byte for byte. `site` navigated to W3C and displayed three images. `busy` alternated seven-point moves while polling the two downloads, with a 12 ms delay outside each timed step. Across two runs and 720 moves, median 9 ms, p95 20 ms, worst 138 ms before either image appeared. The four moves accepting images took 6, 10, 33 and 6 ms. These samples cannot isolate the cause of the stalls. The live rows use the counts of images before and after each move.
- **Launch.** Eight alternating pairs of signed apps ran `Navegador +RTS --gpu on -RTS smoke` outside the checkout. Median lifetime was 425 ms on both, median CPU 350 ms on both, and median peak RSS rose from 103.3 to 105.3 MiB. The first pair took 830 and 1,460 ms. This test opens no website. Keep the first-launch spikes under investigation separately from image loading.

| Test | Control median / p95 | New median / p95 |
| --- | ---: | ---: |
| First raster, linked CSS | 26 / 27 | 26 / 36 |
| Scroll, linked CSS | 16 / 20 | 16 / 20 |
| First raster, plain | 25 / 26 | 24.5 / 27 |
| Scroll, plain | 16 / 20 | 16 / 20 |
| First raster, reserved boxes | 12 / 14 | 12 / 16 |
| Scroll, bitmaps still visible | 10 / 15 | 11 / 18 |
| Scroll, all 16 moves including offscreen | 13 / 22 | 14 / 22 |

There is still a cost while pictures are visible. The median peak RSS with the two synthetic patterns rose from 82.9 to 84.0 MiB in the image harness. On linked CSS the smaller engine harness went from 62.0 to 64.1 MiB. In separate 160 × 120 helper runs the PNG used 0.24 s of user CPU and 18.0 MiB peak RSS. The JPEG used 1.57 s and 23.3 MiB. Network latency and decoder cost both matter on a phone.

No blanket claim of equal speed follows from these runs. The linked first raster reached 52 ms and one plain Back reached 127 ms in the new build. The control also stalled, including a 119 ms scroll in the blank fixture. Recheck slow frames and the first native launch independently. See the [JPEG follow-up](JPEG.md) for the optimized worker and updated measurements. Testing on a low-memory Android phone remains open.
