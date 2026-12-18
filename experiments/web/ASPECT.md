# Proportional CSS backgrounds

Version 0.19.0 continues [stage 3](../../vision.txt). A single background layer supports [`background-size: cover` and `contain`](https://www.w3.org/TR/css-backgrounds-3/#the-background-size), including the slash form `background: url(serra.svg) no-repeat center / cover`. The URL may also follow the size. Invalid combinations such as `cover 20px` leave the preceding declaration intact.

## Geometry and cost

For a 480 × 180 landscape in a 320 × 180 box, centered `cover` trims 80 px from each side. Centered `contain` draws 320 × 120 with 30 px of the background color above and below. Percentages multiply the signed space left on each axis. For example, a horizontal position of 75% with the first crop moves the origin to −120 px.

- [Layout](WebLayout.bend) reserves the padding box before the image arrives. [The cache](Photo.bend) distinguishes the mode, both offsets and the font size used to resolve `em`. The same URL at two different crops can require two requests. Ordinary images keep the original five-field request.
- [The worker](PhotoFetch.bend) checks origin, sizes and position fields before requesting bytes. [Placement](Aspect.bend) uses the larger scale for cover and the smaller for contain. [PNG and JPEG](PhotoCodec.bend) round the scaled dimensions and origin to whole logical pixels and sample the visible intersection. JPEG expansion uses the visible area. [SVG](Svg.bend) uses a valid intrinsic dimension pair or the viewBox ratio, with fractional positioning and four samples per pixel. The [rasterizer](SvgRaster.bend) clips overflow to the positioned viewport.
- The destination tile stays within 496 × 256 and 98,304 logical pixels. The gallery retains the limit of 12 entries and 262,144 logical pixels. A larger fitted box keeps its fallback color. No full-size scaled intermediate or additional viewport buffer is needed. Decoding still has a cost, and the cache charges the full destination including any solid margins.
- Existing limits on same-origin sources, [formats](IMAGES.md), [stacking and transparency](UNDERLAY.md) still apply. One layer is painted once. Repetition, multiple backgrounds and general SVG viewport behavior remain out of scope. Explicit sizes and `auto` retain their previous behavior.

## Windowless checks

Build [PhotoFetch](PhotoFetch.bend) as `build/bg/Imagens` and the reader as `build/bg/Rede`. Run [AspectCheck](AspectCheck.bend) from the browser root. Create `build/aspect/site`, redirect `fixtures` to `split.svg` there and `portrait` to `tall.svg`. Serve that directory on loopback and pass `check` the base URL ending in a slash. The separate `jpeg` mode uses the 239 × 178 baseline fixture as `sample.jpeg`.

[LayerBench](LayerBench.bend) emits the responsive page in `fluid` mode. Serve that page with the `serra` output named `serra.svg`. Run `responsive URL` at 800 → 1,001 → 800 px with a fixed box and URL. It checks the selected size, an invalid override, links and 32 incremental frames against full redraws. The `local` mode accepts a URL serving two visible images. For a side-by-side check, use the `serra` output for both and set a different keyword on each box.

The two-color PNG and SVG cases checked both edge anchors, a center crop, bottom alignment, negative offsets and both edges of the matte. The SVG has a nonzero viewBox origin and shapes extending past the viewport. A tall SVG would span 64 × 8,192 at cover scale. Its top, middle and bottom crops each fit a 64 × 64 tile. The JPEG test sampled the original edges and the interior at scale one. Ordinary JPEG and SVG transfers matched 0.18.0 byte for byte. Seven invalid requests, including one with a different origin, made zero HTTP requests.

The local responsive test requested the same URL twice for the two modes and reused the initial result on return. Both the saved and live IANA captures matched at 380, 800, 1,000 and 1,001 px. Each pass compared 64 incremental frames with full redraws. Hacker News matched at 800 px. The preview and linked stylesheet responses on both saved pages were unchanged.

## Measurements

[Raw samples](aspect-runs.tsv) compare 0.18.0 → 0.19.0 on macOS in alternating order. Times are in ms and peak memory is in MiB. Table entries are medians except for the pooled step p95 and maximum. The runs are windowless and exclude Metal presentation, window startup and live network latency. Each 800 px replay starts with a saved layout reply. Open covers decoding, layout and drawing the first frame before inserting the image. Scrolling covers four round trips of 16 moves each way at 14 CSS px per step. Total process CPU and memory also include font preparation and tile insertion.

Use the [guide](LayerBench.bend) with a 320 × 180 header, a short heading, a solid `#e5eeea` backdrop, centered landscape, no compass image and six additional copies of the article. The comparisons answer different questions.

- **Unchanged CSS** compares the exact page across releases. The previous parser dropped both keywords, giving a 320 × 180 automatic viewport. For this SVG the default centered meet happened to match centered contain, down to the packed tile. Cover now fills the box. Both old replies were identical.
- **Explicit reference** uses 480 × 180 for cover or 320 × 120 for contain on 0.18.0. Both 1,600 × 1,120 PNGs match the new keyword versions byte for byte, with 32 scroll checks per replay. These references change how much area the old renderer paints. In particular, the explicit contain reference avoids compositing 60 rows of margins.
- **Initial harness** used the explicit references and a new test executable that also included responsive checks. The other replays use the same 0.18.0 harness source on both builds to avoid counting extra test code in resident memory.

| Replay at 800 px | Pairs | Open | 128 moves | Step p95 | Max | CPU | Peak RSS | Peak footprint |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Cover, unchanged CSS | 16 | 11 → 11 | 439 → 366.5 | 6 → 6 | 415 → 54 | 1305 → 1240 | 17.95 → 17.85 | 15.76 → 15.61 |
| Contain, unchanged CSS | 16 | 10 → 10 | 347.5 → 352 | 4 → 5 | 9 → 9 | 1115 → 1135 | 17.97 → 17.90 | 15.80 → 15.66 |
| Contain, unchanged CSS repeat | 24 | 10 → 10 | 313 → 311.5 | 4 → 4 | 16 → 11 | 1030 → 1010 | 17.80 → 17.89 | 15.62 → 15.67 |
| IANA | 18 | 13 → 13 | 285 → 284 | 4 → 4 | 14 → 23 | 1180 → 1140 | 18.23 → 18.27 | 15.95 → 15.95 |
| Cover, explicit reference | 18 | 11 → 11 | 409.5 → 382.5 | 5 → 5 | 11 → 10 | 1175 → 1130 | 18.02 → 17.80 | 15.83 → 15.56 |
| Contain, explicit reference | 18 | 11 → 10.5 | 351.5 → 385.5 | 5 → 5 | 21 → 17 | 1105 → 1145 | 17.87 → 18.09 | 15.67 → 15.87 |
| Cover, initial harness | 12 | 10 → 10 | 329 → 332 | 5 → 4 | 17 → 40 | 1040 → 1020 | 17.87 → 18.22 | 15.67 → 15.56 |
| Contain, initial harness | 12 | 10 → 10 | 311.5 → 331.5 | 4 → 4 | 12 → 6 | 1040 → 1080 | 18.16 → 18.41 | 15.99 → 15.77 |
| IANA, initial harness | 12 | 12 → 12 | 240.5 → 242 | 3 → 3 | 6 → 42 | 1035 → 1035 | 18.16 → 18.73 | 15.86 → 16.00 |

Across 40 contain pairs with the same HTML, the median total was 334.5 → 335.5 ms, step p95 was 4 → 4 ms, and peak RSS was 17.91 → 17.89 MiB. The first pass's 1 ms p95 increase did not repeat. The median paired change in total time was +1.5 ms. Against the smaller explicit tile there is a measurable cost, +34 ms per 128 moves and +0.20 MiB peak footprint in the matched harness.

Cover with unchanged CSS took less time in 12 of 16 pairs, with a median paired change of −21.5 ms per 128 moves. Four of 2,048 new steps exceeded 16 ms, including one at 54 ms. Both builds had outliers. The difference between the two medians overstates the typical paired gain. IANA had a single 23 ms step in the matched pass. These runs cannot rule out rare stalls.

## Worker cost

Each row measures a separate process using loopback responses. Peaks cannot be added to infer simultaneous memory use. The macOS timing utility reports CPU and wall time at 10 ms precision. A displayed zero is below that resolution.

| Helper | Pairs | Wall | CPU | Instructions (millions) | Peak RSS | Peak footprint |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Preview, IANA | 12 | 10 → 10 | 0 → 0 | 70.4 → 70.5 | 4.97 → 5.02 | 2.22 → 2.22 |
| Preview, Hacker News | 12 | 30 → 30 | 20 → 20 | 345.3 → 345.5 | 7.92 → 7.97 | 5.05 → 5.04 |
| Linked CSS, IANA | 16 | 30 → 30 | 30 → 30 | 356.2 → 356.6 | 8.39 → 8.38 | 5.36 → 5.36 |
| Linked CSS, Hacker News | 16 | 60 → 60 | 60 → 60 | 752.1 → 752.2 | 6.53 → 6.75 | 3.52 → 3.52 |
| Image, unchanged CSS, cover | 12 | 10 → 20 | 10 → 10 | 174.2 → 229.2 | 3.68 → 3.65 | 1.72 → 1.63 |
| Image, unchanged CSS, contain | 12 | 10 → 10 | 10 → 10 | 174.2 → 175.7 | 3.66 → 3.73 | 1.70 → 1.72 |
| Image, explicit reference, cover | 12 | 20 → 20 | 20 → 10 | 288.1 → 228.2 | 3.70 → 3.64 | 1.74 → 1.63 |
| Image, explicit reference, contain | 12 | 10 → 10 | 10 → 10 | 169.2 → 175.2 | 3.56 → 3.73 | 1.61 → 1.72 |

The unchanged page sent 22,407 bytes from the image helper on both old requests and on the new contain request. Cover sent 19,044 bytes but took an extra 10 ms of median wall time in the background to paint the larger landscape. The manual reference transfers were 27,974 bytes for cover and 16,992 for contain. The foreground draws its first frame before receiving any of these tiles.
