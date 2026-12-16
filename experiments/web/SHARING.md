# Sharing styles and rows across viewport widths

The [width experiment](MEDIA.md) exposed a problem with positional reuse. On the saved Hacker News page a single extra mobile row shifted almost everything that followed. Only 58 rows still matched at their original position. Returning to the desktop rules sent 425 references and built a second copy of the same block tree.

## Implementation

- [StylePool](StylePool.bend) interns up to 48 computed styles for one adaptive response. Equality compares every field. The [worker](StyledHtml.bend) formats each entry once and reuses its index in groups, paragraphs and inline spans. Larger sets retain all their styles as literals beyond the limit. Hidden elements do not occupy entries. The preview and ordinary documents bypass the pool.
- [Widths](Widths.bend) checks the complete row including link ID, target and image metadata before emitting a reference. `=` takes the same position, `<` the previous position and `>` the next, all in the first profile. Other differences remain literal. This recovers 238 additional rows on Hacker News. A switch back to the first rule set emits a single `R` record.
- [Content](Content.bend) validates definitions before use and accepts old responses. An alias shares the original decoded block tree. A row reference never refers to a later profile. The style table and token list are temporary. There is no global cache, lookup at scroll time, or new layout work on resize. The existing six-interval and 128,000-character limits still apply.
- If all widths render identically, the decoder returns an ordinary styled document. The worker no longer repeats the cascade to regenerate literal CSS. This matters on the IANA control.

## Checks

[MediaRules](MediaRules.bend) exercises displaced rows with equal labels and different destinations, aliases, older replies, missing styles and invalid references. [MediaCheck](MediaCheck.bend) adds 52 colors, inline links and an extra row at intermediate widths. Its three rasters match the corresponding static pages. The previous eight guide screenshots match 0.14.0 byte for byte, and the 36 scroll comparisons, keyboard tests and loopback resize during download pass.

[MediaBench](MediaBench.bend) loads the two saved responses in the same engine and checks every viewport pixel, link destination and hit box including offscreen links. Both documents passed at 800, 299, 300, 380, 560, 750, 751 and back at 800 CSS px (112 links for Hacker News, 36 for IANA). The 800 px Hacker News and 72-link PNGs also matched between separately compiled binaries.

## Measurements

[Raw runs](sharing-runs.tsv) on macOS against `213c36b` (0.14.0). Successive pairs alternate order and use fresh processes. All numbers below are medians except p95 and maximum. Time is in ms, memory in MiB. Peak RSS and peak footprint come from `/usr/bin/time -l` and cover the whole replay. They are separate high-water marks. They cannot establish idle retention, device performance or total memory across processes.

### External CSS

The loopback helper experiment includes process launch and the existing same-origin CSS requests. Timings use 10 ms resolution. The initial 32-entry prototype sent 52,200 bytes for Hacker News. The final table used 35 entries and reduced the original 98,854 bytes to 37,160 (−62.4%). The bounded list has room for computed intermediate styles as well as those present on screen.

| Site | Helper time | CPU | Peak RSS | Peak footprint | Instructions, millions |
| --- | ---: | ---: | ---: | ---: | ---: |
| IANA | 20 → 20 | 20 → 10 | 8.16 → 8.17 | 5.55 → 5.53 | 259.64 → 245.43 |
| Hacker News | 60 → 60 | 60 → 50 | 7.55 → 6.17 | 4.92 → 3.53 | 799.31 → 744.95 |

These are 12 pairs per site. IANA went from 9,803 bytes to 4,615 (−52.9%) even though every supported width produces the same layout. The RSS difference on IANA is one 16 KiB page. The 10 ms granularity limits conclusions about CPU time.

### Windowless rendering

Open includes decoding or parsing, layout and first CPU paint after fonts are ready. It excludes process launch, Metal and network. The Hacker News row begins with the finished external CSS response, so it measures applying styled content. The 72-link replay times the preview first. It then prepares, applies and paints the other widths before scrolling. That experiment includes the helper's work inside the replay process. The actual app runs it separately.

| Input | Pairs | Open | Steps, total | p95 step | Longest step | CPU | Peak RSS | Peak footprint |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 72 links, settled | 12 | 21 → 21 | 410.5 → 405 | 5 → 5 | 16 → 10 | 1590 → 1565 | 22.74 → 22.24 | 20.09 → 19.53 |
| 72 links, preview | 12 | 21 → 21 | 388.5 → 393.5 | 4 → 4 | 44 → 6 | 1475 → 1480 | 20.99 → 20.88 | 18.35 → 18.20 |
| Hacker News, styled | 12 | 44 → 37 | 488 → 488.5 | 6 → 6 | 22 → 11 | 1860 → 1860 | 29.38 → 26.91 | 27.34 → 24.86 |
| 4 resizes | 8 | 31 → 28 | 53 → 53.5 | 19 → 18 | 20 → 18 | 280 → 290 | 19.98 → 19.61 | 17.67 → 17.20 |
| 128 resizes | 8 | 30.5 → 27 | 2102.5 → 1961 | 23 → 23 | 38 → 40 | 7245 → 7005 | 25.59 → 25.30 | 23.28 → 22.91 |
| Grid, fixed | 8 | 20 → 20.5 | 377.5 → 382 | 5 → 4 | 12 → 11 | 1385 → 1385 | 20.75 → 20.75 | 18.13 → 18.09 |
| Gallery | 8 | 31.5 → 32 | 363 → 385 | 5 → 5 | 7 → 12 | 1465 → 1510 | 21.88 → 22.28 | 19.29 → 19.59 |
| News and logo, fixed | 8 | 37 → 37 | 495.5 → 492 | 8 → 5 | 15 → 9 | 1825 → 1820 | 26.95 → 27.16 | 24.85 → 25.02 |

Scroll replays take 128 steps of 14 px. Resize replays cycle 800 → 560 → 380 → 560 → 800 with all styles prepared up front. Their open column includes that setup. The resize times include the whole 2× CPU draw. Step p95 uses nearest rank over all steps in a row. The maximum is the slowest individual step, including first runs.

The 72-link preview took 21 ms on both builds. The separate preparation and repaint went from 28 to 25 ms. For Hacker News the median load phase fell from 25.5 to 19 ms, while paint held at 18 ms. The full 128-resize sequence used 0.29 MiB less peak RSS, with the same 16 ms median and 23 ms p95 per change. Its largest step rose from 38 to 40 ms. Total resize time moved more than instruction count or typical step time. The earlier trial even reversed the direction of the total. These runs do not establish a resize speedup.

The gallery control has no media queries. Its first eight pairs got slower. A 14-pair repeat starting with the new build (`reuseGallery`) gave 468 → 557.5 ms total. A further ten rounds rotating both builds and thread settings (`reuseLanes`) gave 414.5 → 388 ms at default settings and 595.5 → 634.5 ms with one thread (`old1` and `new1`, add `+RTS --threads 1 -RTS` before the arguments). Across all 32 default pairs, total scroll was 434.5 → 418.5 ms but p95 went from 5 to 6 ms and maximum from 10 to 13 ms. No default gallery step exceeded 16 ms. The higher tail remains a caveat. The direction of total time changed between series, and the data cannot isolate a cause. No scroll or thread policy changed.

### Earlier trials

`sharePilot` records three exploratory pairs with 32 slots during compilation. Use it for the payload comparison only. The next trial (`shareWorker`, `shareReady`, `shareNews`, `shareResize`, `shareControl`) had 48 slots but repeated the cascade when the width variants agreed. IANA retired 259.81 → 284.32 million instructions despite measuring 20 ms both ways. Hacker News rendering peaked at 29.34 → 26.83 MiB RSS. The 128-resize replay had a 15 ms median step in both builds and 36 → 54 ms maxima. The final series above (`reuse*`) removes the redundant pass. All samples remain in the data.

### Reproduction

Use the [same compiler, packages and fonts](MEDIA.md#reproduce), with the same updated `MediaBench.bend` in both trees. Run the following in the browser root, without a window.

```zsh
unset BENDRTS
mkdir -p build/selectors build/svg build/media
for name in MediaCheck MediaBench Fetch; do
  bun --smol ../bend/bend2/main.ts "experiments/web/$name.bend" -o "build/svg/$name"
done
build/svg/MediaCheck
build/svg/MediaBench resize media check
for args in "width preview time" "width settled time" "resize media short" "resize media long" "grid cards time" "gallery scroll" "current time"; do
  /usr/bin/time -l build/svg/MediaBench $=args
done
```

Use the [loopback helper procedure](SELECTORS.md#reproduce) with identical saved HTML, document URL and external stylesheets. Keep these captures outside Git. Run `build/svg/MediaBench compare old.reply new.reply` in the updated tree. To measure saved content place each corresponding reply at `build/svg/prior.reply` in separate test directories with the same prepared fonts and run each binary with `prior time`. Use `prior dump` and `width settled dump` for raster comparisons. The [two-file fixture](MEDIA.md#reproduce) checks resizing while CSS is pending.
