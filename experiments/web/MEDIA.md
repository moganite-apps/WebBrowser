# CSS width media queries

For the 0.14.1 follow-up see [shared styles, shifted rows and repeated layouts](SHARING.md). The implementation notes and measurements below describe 0.14.0.

[Page fidelity](../../vision.txt) on macOS, 0.14.0. The same guide has three columns at 720 CSS pixels and above, two at 481–719, and one up to 480. These are breakpoints in the [test page](MediaCheck.bend). Each site supplies its own rules.

## Behavior and limits

- [Media](Media.bend) uses the [viewport width](https://www.w3.org/TR/mediaqueries-4/#width) in logical pixels, independent of backing scale. It supports `width:`, `min-width:`, `max-width:`, strict and inclusive inequalities in either direction, and chained ranges such as `(30em < width <= 45rem)`. Lengths use px, em or rem with a 16 px initial size. Queries allow `screen`, `all`, `only`, `and` and comma alternatives. Unsupported conditions such as orientation, height, `not`, color scheme and print do not match. A query is limited to 512 characters and eight alternatives.
- [Cascade](Cascade.bend) intersects nested media blocks with [style and link conditions](Sheets.bend), preserving selector precedence and document order. Repeat links share one request and retain their individual conditions. A supported link can be fetched before it matches. The existing [same-origin and size limits](EXTERNAL.md) still apply.
- For HTML up to 128 KiB the [helper](Fetch.bend) sends the current embedded styles first. It uses the existing deferred CSS job to prepare other widths and linked styles. A resize during this job can briefly show the preview's rules. The update uses the **latest** width and waits for scrolling to settle. Larger accepted HTML uses the synchronous embedded path.
- [Widths](Widths.bend) filters impossible selectors, keeps up to five changes (six intervals) and skips the entire rule if its bounds would overflow that budget. [StyledHtml](StyledHtml.bend) reuses the first result when the same rules become active again. It drops consecutive equivalent outputs and writes unchanged rows as references. An adaptive payload over 128,000 characters falls back to unconditional rules.
- [Content](Content.bend) checks and decodes the rows. The window lays out the selected variant on resize, without another stylesheet request. [Browser](Browser.bend) clears stale hit regions and remaps focus and the reading position. The history cache stores the completed document, never the source snapshot. Scroll uses the existing renderer.

## Windowless checks

[MediaRules](MediaRules.bend) runs the previous selector checks and covers fractional and exact bounds, query lists, unsupported conditions, nesting, source order, specificity, linked sheets invalid responses, whole-rule limits, the payload boundary and duplicate styles. [MediaCheck](MediaCheck.bend) compares the entire raster with static CSS in this engine at 380 (1× and 2×), 480, 481, 560, 719, 720 and 800 px. It also checks 36 scroll frames, click targets, keyboard focus and a return to desktop width.

## Measurements

[Raw runs](media-runs.tsv) on macOS, no visible window. Each timed process starts fresh. The browser replay uses prepared fonts and the CPU rasterizer. Open is the median of load plus first paint within a run. It excludes process launch, network, fonts and Metal. Scroll is median total time for 128 steps of 14 px, with nearest-rank p95 pooled over the steps. CPU, peak RSS and peak footprint come from `/usr/bin/time -l` for the **entire process**, including preparation and scrolling. Process peaks do not measure retained memory and must not be added together.

| Replay at 800 px | Pairs | Open ms | Scroll ms | p95 ms | CPU ms | Peak RSS MiB | Peak footprint MiB |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 72 links, static → responsive | 24 | 20 → 20 | 377 → 387 | 4 → 4 | 1395 → 1515 | 20.33 → 22.50 | 17.97 → 19.90 |
| Existing auto-fit Grid | 8 | 20 → 20 | 383.5 → 388 | 4 → 4 | 1340 → 1350 | 20.30 → 20.46 | 17.94 → 17.87 |
| Gallery | 8 | 31 → 31 | 366.5 → 365.5 | 4 → 4 | 1435 → 1415 | 21.77 → 21.90 | 19.34 → 19.32 |
| Existing news rows with logo | 8 | 36 → 36 | 503.5 → 507.5 | 5 → 5 | 1800 → 1790 | 26.36 → 26.71 | 24.33 → 24.56 |
| New Hacker News CSS response | 10 | 36 → 43 | 501 → 504 | 5 → 6 | 1810 → 1830 | 26.42 → 29.13 | 24.42 → 27.02 |

- `mediaRoutes` rotates 12 rounds across the previous static control (`before`), a prototype that prepared all widths up front (`eager`), the first visible result only (`preview`) and the finished page (`settled`). All four produced identical pixels. Preparing every width before paint took 30.5 ms versus 20 ms for each other path. `mediaRepeat` alternates another 12 pairs starting with the finished page.
- The finished replay serially prepares, applies and repaints alternate styles **after** the first image. That work took a median 28 ms, with a 108 ms first run. The real app runs the helper separately. The replay includes its work in the same process, so the 2.17 MiB increase is a combined peak. Eight of 3,072 scroll steps exceeded 16 ms, all in the first run (maximum 52 ms). The repeat peaked at 7 ms. The static control peaked at 6 ms. Stable p95 did not eliminate slower outliers.
- `mediaControls` uses unmodified inputs, including a news response that bypasses parsing CSS. No step exceeded 8 ms.

### Repeated window resizing

`mediaResize` alternates six pairs each at four and 128 changes. A cycle starts at 800 px, visits 560, 380 and 560, then returns to 800. The auto-fit Grid and explicit media variants match pixel for pixel at each size and retain all 72 links. Each timed change includes layout and a full 2× CPU draw, starting from a document with its styles already available. The initial load in this probe deliberately prepares all variants before the loop, so it is not the preview benchmark.

| Changes per process | Median change ms, Grid → media | p95 ms | Total ms | Peak RSS MiB | Peak footprint MiB |
| --- | ---: | ---: | ---: | ---: | ---: |
| 4 | 13 → 13 | 16 → 16 | 51 → 51.5 | 19.17 → 19.91 | 16.83 → 17.56 |
| 128 | 16 → 15 | 20 → 19 | 1957 → 1922 | 25.34 → 26.34 | 23.00 → 24.01 |

The longer runs peaked higher on both paths. The gap between paths was 0.74 MiB after four changes and 1.00 MiB after 128. These are separate process peaks. They cannot establish a memory plateau or predict device performance.

### External CSS

Two series each alternated ten pairs per site on saved HTML and same-origin CSS over loopback. This measures the short-lived `Rede styles` job, including launch, at 10 ms time resolution. The first prototype (`mediaWorker`) joined and split serialized rows repeatedly and styled both sides of the same range separately. Hacker News took 50 → 110 ms and 5.89 → 13.10 MiB peak RSS. The final helper (`mediaWorkerFinal`) kept the same adaptive reply and reused the repeated desktop rules.

| Final comparison | Wall ms | CPU ms | Peak RSS MiB | Peak footprint MiB |
| --- | ---: | ---: | ---: | ---: |
| Hacker News | 40 → 60 | 30 → 60 | 5.83 → 7.53 | 3.35 → 4.91 |
| IANA | 10 → 20 | 10 → 20 | 8.06 → 8.15 | 5.55 → 5.53 |

Hacker News now uses the narrow stylesheet from 300 through 750 px. Its payload grew from 49,424 to 98,854 bytes. All 425 desktop rows above 750 reuse the first profile. IANA produced the original 9,803 bytes after collapsing equivalent results. These pages still take more helper CPU. The temporary RSS increase on Hacker News is a remaining cost.

`mediaNews` replays the two saved helper responses with the same driver (`prior time`, no image injection). The 800 px screenshots were identical, including 112 links. The 36 → 43 ms comparison above measures decoding, laying out and drawing the **finished** result. This is the cost of applying external CSS, separate from the first preview. Reducing duplicate work in this step is still open.

## Reproduce

Use the [pinned toolchain, fonts and fixtures](GRID.md#reproduce-without-opening-a-window). Build from the project root. No window or Metal presentation is required.

```sh
unset BENDRTS
mkdir -p build/svg build/media build/selectors
for name in MediaCheck MediaBench Fetch; do
  bun --smol ../bend/bend2/main.ts "experiments/web/$name.bend" -o "build/svg/$name"
done
build/svg/MediaCheck
for mode in fixed preview settled; do
  build/svg/MediaBench width "$mode" dump
  cmp build/selectors/fixed.png "build/selectors/$mode.png"
  /usr/bin/time -l build/svg/MediaBench width "$mode" time
done
build/svg/MediaBench resize media check
for kind in grid media; do
  /usr/bin/time -l build/svg/MediaBench resize "$kind" short
  /usr/bin/time -l build/svg/MediaBench resize "$kind" long
done
```

For a static baseline at `c9edfd2`, keep the imports of Base, Prior and F, the `source`, `run` and `main` functions of [MediaBench](MediaBench.bend), drop the `resize` case, and replace the call to `opening` with `Prior.measure(source(name),String.eq(mode,"dump"),name,fs)`. Use `width fixed time` there. For the final replay of each saved Hacker News response, use it as `build/svg/prior.reply` in separate test directories with the prepared fonts and run `prior dump` and `prior time`. The unchanged controls use `grid cards time`, `gallery scroll` and `current time`. For the helper use the [loopback method](SELECTORS.md#reproduce). Saved pages stay local.

For the optional network check, serve these two files on 127.0.0.1 port 48391 and run `build/svg/MediaCheck "$(pwd)/build/svg/Fetch"`. Expect one request each for the document and CSS across the narrow → wide → narrow → wide sequence.

`width.html`

```html
<style>body,a{margin:0;line-height:20px}@media(max-width:480px){.first{display:none}}</style><link rel='stylesheet' href='width.css' media='(min-width:481px)'><body><nav><a class='first' href='/a'>One</a><a href='/b'>Two</a></nav></body>
```

`width.css`

```css
@media screen and (min-width: 31rem){nav{display:grid;grid-template-columns:1fr 1fr}}
```
