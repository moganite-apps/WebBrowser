# Responsive CSS background images

[Stage 3](../../vision.txt) now paints the logo on the [IANA home page](https://www.iana.org/). The saved sheet selects a 128 × 50 mark at widths up to and including 1,000 CSS px and a 450 × 175 version above that. Neither the site nor either filename is special to the renderer.

For text, links, positioning and clipping in 0.18.0, see [backgrounds behind content](UNDERLAY.md). Version 0.19.0 adds [proportional sizing with `cover` and `contain`](ASPECT.md).

## What ships in 0.17.0

- [Background](Background.bend) accepts one [CSS image](https://www.w3.org/TR/css-backgrounds-3/#background-image) specified by `url(...)`, with optional quotes, and a reset via `none`. The single-value `background` shorthand also resets the image when it sets a supported color. Preserve URL case. Resolve relative paths against the final external stylesheet URL or the document base for embedded and inline styles. Only same-origin pictures are eligible.
- [Cascade](Cascade.bend) scans at most 32,768 characters of a linked sheet. After 128 closing braces, up to 192 more can contribute blocks mentioning background, display or flex direction. This keeps image replacement, hidden labels and narrow flex columns together. The 192-selector cap still applies. Other late rules can be missed.
- [StyledHtml](StyledHtml.bend) reserves a picture only for a box with explicit positive pixel dimensions and no visible content. Labels hidden by the site's CSS stay hidden. Foreground text takes priority. An enclosing link remains active and the reserved area stays blank until the image arrives. This does not cover painting behind visible text, multiple layers, repeats, positioning or background-size.
- [Images](IMAGES.md) load separately after the HTML preview. Only the visible variant is requested. The cache retains up to 12 entries and 262,144 logical pixels. Widths up to 496 px fit within the existing 98,304-pixel limit per image. The [SVG worker](SVG.md) now accepts 24 KiB, enough for the 23,137-byte compact file. It supports smooth cubics, simple class fills, hidden groups and local two-stop linear gradients in user space with scale and translation. Rasterization happens once per cache miss. No scripts or external gradient resources run.

## Checks

[BackgroundCheck](BackgroundCheck.bend) covers paths, final stylesheet bases, priority, media conditions, hidden children, links, resets, cross-origin rejection and trackers. It also runs [CalcPageCheck](CalcPageCheck.bend). [SvgCheck](SvgCheck.bend) compares smooth paths with explicit control points, samples a reflected gradient and rejects active or external content. [PhotoCheck](PhotoCheck.bend) checks boundary dimensions, codec and transfer rules.

The local snapshot and the live HTTPS page each passed 800 → 1,000 → 1,001 → 380 → 800 px with the helpers extracted from the macOS archive. Image revisions were 1, 1, 2, 2, 2. The local server saw one request for each SVG. The compact layout has 35 links because the sheet hides the introduction, including “Learn more”. The wide layout has 36. Image arrival preserved every link rectangle. On each site run 32 incremental frames at 800 and 32 at 1,001 matched full redraws pixel for pixel. The checks compare this engine's two paint paths. The SVG is rasterized at logical resolution, so edges can look soft at 2×.

Both initial preview replies matched 0.16.0 byte for byte. The IANA styled response grew from 5,692 to 8,458 bytes. At 800 px the compact replay matched the live browser state on the same local fixture. The original stylesheet produced the same response as a control explicitly repeating `display:flex` in the narrow column rule. The Hacker News response stayed at 37,160 bytes with identical pixels at 800 px.

## Local measurements

16 December 2026, Apple silicon, Bend `48afbdd3`. Alternating process order, default thread settings. Times are in ms, peak memory in MiB. Medians are per process. The [raw runs](background-runs.tsv) include all individual scroll steps.

| Helper | Pairs or samples | Wall | CPU | Peak RSS | Peak footprint |
| --- | ---: | ---: | ---: | ---: | ---: |
| IANA preview | 12 | 10 → 10 | 0\* → 0\* | 4.87 → 4.89 | 2.20 → 2.20 |
| Hacker News preview | 12 | 30 → 30 | 20 → 20 | 7.77 → 7.83 | 5.05 → 5.05 |
| IANA external CSS | 16 | 20 → 30 | 20 → 20 | 8.08 → 8.25 | 5.31 → 5.34 |
| Hacker News external CSS | 16 | 60 → 60 | 50 → 50 | 6.23 → 6.34 | 3.48 → 3.48 |
| Compact SVG | 10 | 40 | 30 | 5.30 | 3.22 |
| Wide SVG | 10 | 150 | 145 | 4.97 | 2.89 |

Each helper measurement includes launch, loopback transfer and serialization. The OS reports user and system time separately in 10 ms steps. \* Both displayed as zero in the median preview, so small differences are unresolved. The first previous-version IANA preview took 440 ms. Early development runs during compilation also reached 950 ms for CSS and 410 ms for the compact image. These isolated values do not establish the cause or bound cold starts.

The extra pass through IANA CSS raised median instruction count from 268 to 352 million. It runs after the preview. The image worker then transfers 16,555 or 50,812 bytes once per cache miss. The worker peaks are separate from the renderer. The measurements do not establish total live memory or time to the final logo over a public connection.

## Scroll and memory

| Replay at 800 px | Pairs | Open | 128 moves | Step p95 | Max | CPU | Peak RSS | Peak footprint |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| IANA 0.16.0 → 0.17.0 | 20 | 15 → 12 | 294 → 212 | 4 → 3 | 8 → 18 | 1155 → 960 | 19.78 → 18.23 | 17.64 → 15.99 |
| Fixed new layout, blank → compact image | 12 | 12 → 12 | 173 → 237.5 | 2 → 3 | 11 → 15 | 740 → 985 | 17.09 → 18.40 | 14.92 → 16.14 |
| Hacker News, unchanged input | 12 | 39 → 38 | 491.5 → 474.5 | 6 → 6 | 16 → 32 | 1845 → 1840 | 27.00 → 27.27 | 24.82 → 25.10 |

At 2×, [VariableBench](VariableBench.bend) uses prepared fonts and starts the open clock at decode of the completed style response. It stops at first CPU paint, before image arrival. The replay loads the previously prepared tile, draws the arrival frame and then measures 128 moves of 14 px. The step p95 pools movements. Process CPU and memory cover the entire run. There is no native window, Metal presentation or network in this replay.

- **Whole page** (`sameOpen`). The same new binary opened both releases' replies. Scrolling improved in 19 of 20 pairs and peak RSS fell in all 20. One new step out of 2,560 exceeded 16 ms. The new narrow layout has less visible text, so this gain cannot be attributed to the logo.
- **Compact image** (`samePaint`). Identical reply, geometry and renderer, with or without the cached pixels. The difference between medians was +1.31 MiB peak RSS and +64.5 ms per 128 moves (about 0.50 ms per move). This is a real cost. The 450 × 175 image passed the pixel and cache checks, but its scroll cost was not profiled.
- **Unchanged page** (`sameHN`). Previous and current renderer builds of the same benchmark ran without an injected image. The median within-pair peak RSS change was −0.055 MiB, with seven of twelve decreases. The difference between group medians went the other way. Two new moves out of 1,536 exceeded 16 ms. This sample cannot rule out small changes in memory or rare pauses.

The first series used a previous [VariableBench](VariableBench.bend) binary against the larger new test harness. IANA's median scroll time went from 289 to 212 ms and peak RSS from 19.83 to 18.88 MiB. Two of 2,560 new movements exceeded 16 ms, with a maximum of 22 ms. On unchanged Hacker News the larger test program reported 26.80 → 27.61 MiB RSS. This prompted the matched checks above. The file includes the initial version comparison (`bgRender`), its image-only control (`bgPaint`) and the unchanged page (`bgHN`).

## Reproduce

Use the [fonts and build environment](MEDIA.md#reproduce) and [local captures](SELECTORS.md#reproduce). Run from the project root.

```zsh
unset BENDRTS
mkdir -p build/bg build/svg
for pair in Fetch:Rede PhotoFetch:Imagens BackgroundCheck:BackgroundCheck SvgCheck:SvgCheck PhotoCheck:PhotoCheck VariableBench:VariableBench; do
  bun --smol ../bend/bend2/main.ts "experiments/web/${pair%:*}.bend" -o "build/bg/${pair#*:}"
done
build/bg/SvgCheck
build/bg/PhotoCheck
build/bg/BackgroundCheck
build/bg/BackgroundCheck site https://www.iana.org/
```

The optional site run expects the two sizes above. The remote site may change. A local server can instead serve the same HTML with its sheet and both SVG files at their original paths. This run saves `build/bg/iana-<width>.png` and uses no native window. The frozen stylesheet was `iana_website.68dd615b61e5.css`. The two assets were `iana-logo-header-notext.9385bc9b108d.svg` and `iana-logo-homepage.3914c6f1ab9d.svg`.

Time `Rede preview 800` with the URL on stdin and `Rede styles` with URL, newline and saved HTML. For `Imagens` pass tab-separated page URL, asset URL, width, height and 16777215. Use the [existing replay](SvgReplay.bend) with the saved stylesheet responses in `build/svg/prior.reply` and `build/svg/current.reply` and the compact worker output in `build/svg/y18.tile`. Run `build/bg/VariableBench current dump` for a pixel check or `/usr/bin/time -l build/bg/VariableBench current time` for timing. The `prior` mode leaves the cache empty. For the isolated image comparison, use the same new reply in both slots.
