# JPEG reconstruction in the image worker

The 0.4 [image experiment](IMAGES.md) measured 1.57 s of user CPU for a 239 × 178 JPEG drawn into a 160 × 120 slot. That number included the network helper. The 0.5 window, glyph cache, image queue, image limits and Metal compositor are unchanged. Only the helper uses the new JPEG path.

## What changed

Gralha still parses headers and entropy scans, handles progressive refinement, supplies the cosine basis, interpolates chroma and converts colors. [JpegBlocks](JpegBlocks.bend) computes the basis once per image. It dequantizes each coefficient once, keeps each 8 × 8 block in fixed rows and transposes between the two passes. Each dot product retains the original F32 summation order. A padded row writes eight packed samples in a single tree update.

[PhotoCodec](PhotoCodec.bend) samples these planes at the same source coordinates as before. For equal or smaller destinations it skips the intermediate full-resolution RGB image. Enlargement uses the full raster to avoid doing color conversion repeatedly for the same source pixel. No lower quality setting, change in sampling or second decoder dependency is needed.

## Results on this Mac

Nine rounds rotated three modes on the same local file. Stage times are elapsed milliseconds. User CPU and maximum resident memory come from `/usr/bin/time -l` for each process. The table gives independent medians. The final column includes converting the requested pixels in direct mode. [Raw measurements](jpeg-runs.tsv) include slow runs.

| Mode | User CPU | Peak RSS | Scans | IDCT | Full RGB | Fit and encode |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Gralha reference | 1,590 ms | 9.2 MiB | 307 | 1,507 | 359 | 12 |
| Packed blocks | 570 ms | 6.9 MiB | 314 | 155 | 301 | 12 |
| Direct sampling | 410 ms | 4.7 MiB | 329 | 113 | 0 | 100 |

Three alternating pairs using the actual HTTPS helpers returned identical 121,777-byte image records. Median user CPU fell from 1.87 s to 0.53 s, total CPU from 1.91 s to 0.55 s and peak worker RSS from 21.8 to 17.7 MiB. Median retired instructions fell from 16.59 billion to 4.48 billion. Elapsed time including the network fell from 3.24 s to 1.59 s. CPU times on the same Mac varied from the original observation, so compare within each series.

## Window and scrolling

On this Mac the signed app smoke test opens an empty window, presents four frames and closes. In 16 alternating pairs median lifetime was 630 ms in 0.4 and 735 ms in 0.5. User CPU was 175 ms in both. Median peak RSS was 97.5 and 97.3 MiB. The first pair took 2,670 and 1,880 ms. A separate six-round comparison rotated all orders of the old app, the standard 0.5 bundle and the same bundle with a custom Finder icon. Lifetime medians were 575, 590 and 545 ms respectively. No JPEG runs in this test. The variation leaves launch performance unresolved.

[ImageCheck](ImageCheck.bend) ran at 800 × 560 points, 2×, with Metal. Both directories used the same harness, fonts and page helper. Only the image helper differed. The HTML fixture is local. The PNG and JPEG load from httpbin.org. In one live pair the first raster took 37 and 19 ms, and both images arrived by 4,884 and 3,759 ms respectively.

Six paired runs of `busy` alternated seven-point moves 360 times each. A move includes input, polling and drawing. It excludes the 12 ms sleep and native presentation. The nearest-rank p95 is over all moves in each row. [Raw traces](jpeg-scroll.tsv) retain the outliers. A transition from 1 to 2 marks the move receiving the JPEG.

| Move | 0.4 median / p95 / max, ms | 0.5 median / p95 / max, ms |
| --- | ---: | ---: |
| All 2,160 moves per version | 12 / 25 / 69 | 14 / 33 / 405 |
| One image at start | 11 / 20 / 30 | 12 / 22 / 33 |
| JPEG accepted, 6 per version | 9 / 16 / 16 | 9.5 / 23 / 23 |
| Both already present | 13 / 28 / 69 | 16 / 36 / 405 |

The new worker finished earlier. Both images were present at the start of 1,493 moves versus 1,236 previously. The 405 ms stall fell on move 252 of the first new run, after both images arrived.

To hold the move count and visible content fixed, `settled` waits for both images and draws them once before scrolling. Six more pairs ran 120 moves each. The first raster before requesting images took a median 14.5 ms in 0.4 and 17 ms in 0.5. Over 720 moves per version, median / p95 / max were 11 / 23 / 36 ms and 13 / 25 / 57 ms. Median peak harness RSS was 71.4 and 71.5 MiB. Both orders were used three times each.

The worker clearly used less CPU and memory. The page and window results do not establish a speedup or rule out a regression. The first raster runs before the helper starts. In the settled trace it has already exited when scrolling begins. The same renderer consumes identical pixels. Further investigation should replay these frames at a fixed cadence and measure scheduling, raster and native presentation separately. The Android memory target still requires device measurements.

## Fidelity

[JpegCheck](JpegCheck.bend) compares all plane samples on signed, saturated, zero and non-power-of-two fixtures. Fourteen file and size combinations matched the reference byte for byte, including the 160 × 120 timing case. The two 1600 × 1120 Metal screenshots of the live PNG and JPEG page matched each other and the 0.4 capture. Coverage is limited to the listed files and sizes.

- [httpbin](https://httpbin.org/image/jpeg) at 160 × 120, 239 × 178 and 384 × 256. Input SHA-256 `c028d7aa15e851b0eefb31638a1856498a237faf1829050832d3b9b19f9ab75f`.
- [W3C Eiffel Tower](https://www.w3.org/Style/Examples/007/eiffel.jpg) at 167 × 249.
- [Go 1.23 test data](https://github.com/golang/go/tree/go1.23.0/src/image/testdata) at 97 × 65 and 320 × 211. Files are `video-001.cmyk.jpeg` and `video-001.q50.*.jpeg` with suffixes `420.progressive`, `422`, `440` and `444`.

## Reproduce

Use the [pinned macOS build](BROWSING.md#reproduce) from the repository root. Rebuild `Imagens` for the live tests. The local comparison below uses a saved input so HTTP is outside the timed region.

```sh
mkdir -p build/web build/jpeg
curl -fsSL https://httpbin.org/image/jpeg -o build/jpeg/test.jpg
shasum -a 256 build/jpeg/test.jpg
bun ../bend/bend2/main.ts experiments/web/JpegCheck.bend -o build/web/JpegCheck
bun ../bend/bend2/main.ts experiments/web/JpegBench.bend -o build/web/JpegBench
build/web/JpegCheck
for mode in reference blocks direct; do
  /usr/bin/time -l build/web/JpegBench "$mode" build/jpeg/test.jpg 160 120 > "build/jpeg/$mode.out"
  head -1 "build/jpeg/$mode.out"
  tail -n +2 "build/jpeg/$mode.out" > "build/jpeg/$mode.pixels"
done
cmp build/jpeg/reference.pixels build/jpeg/blocks.pixels
cmp build/jpeg/reference.pixels build/jpeg/direct.pixels
```

For the page tests, build [ImageCheck](IMAGES.md#reproduce) once and run it with each version of `build/web/Imagens`. Keep the other files fixed. Run `build/web/ImageCheck +RTS --gpu on -RTS` with one argument from `live`, `busy` or `settled`. The harness resolves fonts and helpers relative to the working directory. `Before` and `Imagens05` in the TSV name the 0.4 and 0.5 HTTPS worker runs. Peak RSS and footprint describe individual processes. They cannot be summed to estimate concurrent memory use.

The benchmark header reports read, entropy and validation, IDCT, full raster preparation, final sampling and packing, then elapsed total in milliseconds. Output after that line is the packed image. The image worker keeps the previous compressed size and pixel limits. The offline benchmark is for known test inputs only.
