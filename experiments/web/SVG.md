# Static SVG images in 0.11.0

The rendering milestone in [the vision](../../vision.txt) includes SVG. The first target is an external, same-origin `<img>` that belongs to a link. The saved [Hacker News](https://news.ycombinator.com/) page previously lost the [18 × 18 logo](https://news.ycombinator.com/y18.svg) and its link. The same input now produces 112 links instead of 111. The logo arrives after the first draw.

See [the follow-up on the 111 ms movement](ICON-SCROLL.md) for controls with no image, a flat tile and the real logo, plus the 0.11.1 changes.

## Scope

- [PhotoFetch](PhotoFetch.bend) accepts HTTP 200 with `image/svg+xml` and checks the 24 KiB limit both against the header and while reading the body. The [image policy](IMAGES.md) still applies to redirects, visibility, timeouts, layout and cache eviction. A rejected image keeps the fallback. No extra request originates inside an SVG.
- [SvgTags](SvgTags.bend) and [Svg](Svg.bend) read a small subset of XML with quoted attributes, groups, titles, descriptions, rectangles, circles, ellipses, polygons and paths. Unsupported content rejects the image. [Local paints](SvgPaint.bend) add simple class fills, hidden groups and two-stop linear gradients for [CSS images](BACKGROUNDS.md). Scripts, event attributes, external references, entities, general stylesheets, geometry transforms, strokes other than `none`, filters and animation remain unsupported. Inline SVG in HTML remains open.
- [Path data](SvgPath.bend) supports decimal numbers, repeated coordinates, implicit lines and absolute or relative `M L H V C S Z`. Cubics use 16 segments. The [rasterizer](SvgRaster.bend) centers a proportional viewBox, resolves fills in paint order, handles nonzero and even-odd winding, and averages four samples per logical pixel over the reserved background. Curves and small details remain approximations. See [paths](https://www.w3.org/TR/SVG2/paths.html), [coordinates](https://www.w3.org/TR/SVG2/coords.html) and [painting](https://www.w3.org/TR/SVG2/painting.html).
- The worker caps markup at 128 tags, descent at eight parents, each path at 96 steps after the initial move and the document at 3,072 edge units. A nonhorizontal path edge costs one unit. A primitive edge costs six, preserving the earlier 512-edge primitive budget. Uniform squares collapse into a single color. The UI gets the same packed tile as for bitmaps, up to 98,304 logical pixels. No vector geometry is retained or evaluated on scroll.
- [Scroll](Scroll.bend) uses the text traversal if all slots are offscreen. One visible slot at most 64 × 64 logical pixels uses the same traversal plus a cached overlay. Larger or multiple visible slots retain the [gallery path](PHOTO-SCROLL.md). The existing revision check still prevents a stale frame if the worker finishes on a wheel event.

## Measurements

16 December 2026, macOS, [Bend 48afbdd3](https://github.com/bendlang/bend/commit/48afbdd350767bbe9ca69c0ee21efcd7d8ff11f1). All runs were windowless. [Raw runs](svg-runs.tsv) include the prototypes and every measured stall. Each final pair alternates its starting build by round. Comparisons use the previous [0.10.5](https://github.com/moganite-apps/WebBrowser/commit/ee96196) behavior on the left.

In the first pass (`spage`), even an offscreen logo kept the gallery traversal active. Median movement rose from 6 to 8 ms on the saved page. The first helper (`shelper`) also linked the HTML tokenizer for SVG and added 0.31 MiB to median peak RSS in both bitmap tests. These observations motivated the viewport check and the smaller XML reader.

### Page replay

Each row combines `sfinal` and `srepeat` for 2,048 moves per build, 14 physical pixels (7 points) at a time, reversing after each 16 steps at 800 × 560 points, 2×. Scroll percentiles pool the moves with nearest rank for p95 and p99. Total scroll, CPU across threads and peak RSS are medians per process. CPU and RSS include setup and shutdown. Movement times resolve 1 ms, process CPU and elapsed times 10 ms.

| Page | Pairs | Scroll p50 / p95 / p99 / max (ms) | >16 ms | Total scroll (ms) | CPU (ms) | Peak RSS (MiB) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Matched 96 × 96 tile | 16 | 4 / 8 / 13 / 26 → 4 / 7 / 9 / 12 | 5 → 0 | 492 → 483.5 | 2300 → 2280 | 20.84 → 20.68 |
| Hacker News | 16 | 8 / 16 / 21 / 33 → 8 / 14 / 18 / 36 | 81 → 40 | 1061 → 1036 | 4865 → 4755 | 29.48 → 30.02 |
| PNG and JPEG | 16 | 4 / 7 / 9 / 14 → 4 / 8 / 10 / 14 | 0 → 0 | 479.5 → 486 | 2210 → 2200 | 22.92 → 22.77 |
| Four repeated pairs | 16 | 3 / 5 / 7 / 18 → 3 / 6 / 9 / 16 | 1 → 0 | 374 → 384.5 | 1650 → 1640 | 22.10 → 21.72 |

The `news` replay uses two network replies from the same saved HTML and linked CSS. Only the newer reply has the linked logo. `mark` uses a synthetic page and injects identical 96 × 96 pixels into a PNG slot or an SVG slot. Both first draws precede injection. The `gallery` and `dense` controls load the same captured PNG and JPEG tiles before painting. The page clock begins after font setup and ends at the first raster. It excludes app startup, network, worker decoding and Metal presentation. The 3 GB phone target remains untested.

The old `mark` and `news` runs used the earlier traversal in the replay harness. The first gallery comparison used the previous [gallery benchmark](PHOTO-SCROLL.md) executable. The repeat used the same driver on both sides, changing the traversal. The `scontrol` series gave both renderers the old news reply without a logo. The two initial prototypes (`spage` and `shelper`) are outside these final comparisons.

The median time through first paint was unchanged at 40 ms for Hacker News. It went from 15.5 to 15 ms for the matched tile, 33 to 31.5 ms for the gallery and 33 to 31 ms for repeated pairs. All four movement medians held. On the news page 81 → 40 moves exceeded 16 ms. Most of that difference occurred in the first round and the worst single step increased from 33 to 36 ms. The second round alone counted one slow move per side. Both galleries used slightly less peak memory but p95 increased by 1 ms and median total scroll time rose by 1.4% and 2.8%. The single-pair gallery median was 3 → 4 ms in the repeat alone. CPU medians fell slightly across all four combined samples. The runs do not establish a uniform speedup.

The median process peak rose by 0.53 MiB on the news page. With the same logo-free reply on both builds, it rose by 0.39 MiB (`scontrol`, 8 pairs). A separate control used one new executable and changed only the reply and attached tile (`sicon`, 12 pairs). Median peak RSS was 29.88 → 30.02 MiB, a difference of 0.13 MiB before rounding. Both variants took 53 ms through first paint and 13 / 22 / 28 ms for median / p95 / p99 movement. Median CPU was 5,585 → 5,680 ms. This series was slower on both sides. The old reply peaked at 45 ms. With the logo, moves 117 and 118 in round 2 took 111 and 76 ms, and move 109 in round 11 took 62 ms. At those offsets the logo was offscreen. The cause of these stalls remains open.

### Worker costs

The `slite` series used a loopback server, eight fresh processes per response and build. The SVG row measures the new worker alone. Each helper has its own peak RSS, so the figures cannot be added to a window peak. A clock reading of 0 ms falls below the 10 ms reporting resolution.

| Local response | Wall median / max (ms) | CPU median (ms) | Peak RSS median / max (MiB) |
| --- | ---: | ---: | ---: |
| HTML | 30 / 50 → 30 / 40 | 20 → 20 | 6.69 / 6.72 → 6.69 / 6.73 |
| PNG | 215 / 270 → 210 / 290 | 215 → 210 | 5.22 / 5.23 → 5.3 / 5.31 |
| JPEG | 410 / 570 → 400 / 510 | 405 → 385 | 6.2 / 6.27 → 6.33 / 6.39 |
| SVG | 0 / 0 | 0 | 3.2 / 3.23 |

The smaller reader reduced the bitmap worker overhead to 0.08 MiB for PNG and 0.13 MiB for JPEG in this sample. Both outputs matched 0.10.5 byte for byte at 112 × 112 and 160 × 120. The 315-byte SVG produced identical 462-byte tiles over loopback HTTP and public HTTPS. Both a wrong media type and an oversized response produced no tile. These are small inputs. A complex vector can cost considerably more within the worker limits.

## Checks and reproduction

Use the [build setup](BROWSING.md) and prepared fonts in `build/reader/`. The first two tests are offline. The image and network helpers ship alongside the window executable. The replay helpers are test-only.

```sh
mkdir -p build/svg
for src in SvgCheck SvgReplay PhotoScrollCheck Fetch PhotoFetch; do
  bun ../bend/bend2/main.ts "experiments/web/$src.bend" -o "build/svg/$src"
done
build/svg/SvgCheck
build/svg/SvgCheck tile > build/svg/mark.tile
build/svg/SvgReplay check
build/svg/PhotoScrollCheck
/usr/bin/time -l build/svg/SvgReplay png
/usr/bin/time -l build/svg/SvgReplay svg
```

For real pages, keep the same HTML, linked CSS and logo for both builds. The saved network content is local test input and can change on a fresh capture. Store the URL on the first line of `build/svg/news.input` followed by HTML. Use a 0.10.5 network helper for `prior.reply` and the current one for `current.reply`. Run the gallery commands with the [captured PNG and JPEG tiles](FRAMES.md#checks-and-reproduction).

```sh
build/svg/Fetch styles < build/svg/news.input > build/svg/current.reply
printf 'https://news.ycombinator.com/\thttps://news.ycombinator.com/y18.svg\t18\t18\t16737792' | build/svg/PhotoFetch > build/svg/y18.tile
for name in prior current; do
  build/svg/SvgReplay "$name" dump
  /usr/bin/time -l build/svg/SvgReplay "$name" time
done
build/svg/PhotoScrollCheck captured
for kind in gallery dense; do
  /usr/bin/time -l build/svg/SvgReplay "$kind" scroll
done
```

[SvgCheck](SvgCheck.bend) checks expected colors, holes, clipping, curves, malformed inputs and resource limits. [SvgPageCheck](SvgPageCheck.bend) checks link bounds, eligibility, arrival, scrolling at 1× and 2× and an icon crossing the viewport edge. [SvgReplay](SvgReplay.bend) compares 32 moves per saved reply to fresh frames in dump mode. [PhotoScrollCheck](PhotoScrollCheck.bend) covers bitmap arrival, repeated images, jumps and odd sizes. These comparisons include the toolbar. They catch stale pixels and do not establish conformance to a full SVG renderer.
