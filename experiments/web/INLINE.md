# Inline layout on macOS

A paragraph can now change weight, color or link target without starting a new line. [InlineCheck](InlineCheck.bend) renders the same field guide at 800 and 380 logical pixels. It also checks punctuation, words split across tags, forced breaks, click boundaries after reflow, keyboard order, image positions and a pixel comparison of cached scroll against a full redraw.

## Scope

- The [worker](InlineSource.bend) collapses ordinary whitespace across elements, preserves nonbreaking spaces and sends one record per paragraph. Simple blocks keep their existing encoding. Explicit `display:block` and `display:inline` override the usual boundary for ordinary text elements. A mixed paragraph carries its parent style, fragments and explicit breaks. [Content](Content.bend) validates these fields before layout.
- [Inline](Inline.bend) measures words with the local fonts, keeps adjacent text without spaces together and aligns text and image bottoms to a shared baseline. [Layout](WebLayout.bend) emits glyph runs, decorations, image slots and link rectangles together. One anchor can own several rectangles and takes a single Tab stop. Two anchors with the same URL stay separate.
- Existing limits on document length, image dimensions and origin still apply. A run or break consumes part of the 240-item budget, so dense articles can end early. This is horizontal left-to-right layout. Full shaping, bidi, hyphenation, inline box edges, arbitrary vertical alignment and inline-block sizing remain open. A long unbroken word can overflow.

## Reproduce

Use the [pinned toolchain and prepared fonts](BROWSING.md#reproduce). Rebuild the window and network helper together. Use the [existing image helper](IMAGES.md) alongside them.

```sh
export BEND_LIB="$PWD/build/hub"
mkdir -p build/inline
cp build/web/Imagens build/inline/Imagens
bun ../bend/bend2/main.ts experiments/web/Fetch.bend -o build/inline/Rede
bun ../bend/bend2/main.ts experiments/web/main.bend -o build/inline/Navegador
bun ../bend/bend2/main.ts experiments/web/InlineCheck.bend -o build/inline/InlineCheck
build/inline/InlineCheck
bun ../bend/bend2/main.ts experiments/web/StyleBench.bend -o build/inline/Bench
for test in plain styled linked column inline; do build/inline/Bench "$test"; done
```

## Five live pages

[PageCheck](PageCheck.bend) is opt-in. It makes public HTTPS requests, records the first document and final render times, and saves local PNGs in `build/inline`. Each run starts a fresh browser state. The page, server and network can change between visits. Inspect images and link counts as well as timing. These runs are separate from the paired offline measurements.

```sh
bun ../bend/bend2/main.ts experiments/web/PageCheck.bend -o build/inline/PageCheck
for page in example iana guide png news; do build/inline/PageCheck "$page"; done
```

One visit per page on this Mac. The document time includes fetching and layout, before painting. The final time includes waiting for scheduled styles and images and drawing, before saving the PNG. The native test suite was still compiling in the background, so these numbers are only a record of that visit.

| Page | Document (ms) | Final (ms) | Links | First viewport |
| --- | ---: | ---: | ---: | --- |
| [Example](https://example.com/) | 697 | 716 | 0 | Centered text |
| [IANA](https://www.iana.org/) | 210 | 401 | 36 | Linked stylesheet applied, link inside the opening paragraph |
| [HTML guide](https://www.w3.org/MarkUp/Guide/) | 206 | 940 | 27 | Portrait beside heading, author link followed by punctuation |
| [PNG](https://www.w3.org/Graphics/PNG/) | 222 | 1,550 | 32 | Three images sharing a baseline and links in prose |
| [Hacker News](https://news.ycombinator.com/) | 3,033 | 4,628 | 112 | Story links wrap, but the table columns and header spacing are missing |

A separate [IANA trip](ExternalCheck.bend) followed About, went Back and Forward, and restored scroll and focus. The offline checks also passed for HTML, CSS, delayed styles, images, keyboard edits and flex reflow. The full article and mixed-paragraph character count both hit a memory fault under the Bend interpreter on this Mac. Both compiled native tests completed, including the two captures. The interpreter failure is unresolved.

## Paired local measurements

The [0.9.1 follow-up](COSTS.md) isolates text density, measures the first launch and edit, and checks the effect of releasing the old page pixels before a redraw.

[Raw results](inline-runs.tsv) compare [0.8](https://github.com/moganite-apps/WebBrowser/commit/f9d22d5) and 0.9 on the same Mac. Copy this revision's `StyleBench.bend` and `TextCount.bend` into the earlier source tree to use identical inputs. Each case alternates launch order across eight pairs, with 16 scroll steps per process. Loading includes HTML, style resolution, decoding the worker format and layout. First paint ends after rasterization. The linked stylesheet is supplied in memory. CPU is user plus system for the whole process, RSS is its peak resident memory. Figures are medians unless indicated.

| Input | Load + paint (ms) | Scroll median / p95 / max (ms) | Back (ms) | CPU (ms) | RSS (MiB) |
| --- | ---: | ---: | ---: | ---: | ---: |
| Plain | 22.5 → 22 | 10 / 13 / 14 → 10 / 12 / 14 | 25 → 25.5 | 740 → 745 | 38.3 → 37.6 |
| Embedded CSS | 23 → 23 | 10 / 13 / 15 → 10 / 14 / 18 | 25.5 → 25 | 765 → 740 | 38.1 → 37.6 |
| Linked CSS | 23 → 22 | 10 / 13 / 15 → 10 / 12 / 14 | 24 → 24 | 760 → 725 | 38.1 → 38.1 |
| Flex column | 24 → 24 | 10 / 13 / 29 → 10 / 12 / 13 | 24.5 → 24.5 | 730 → 740 | 39.0 → 38.3 |
| Mixed paragraphs | 22.5 → 25 | 7 / 9 / 11 → 10 / 12 / 25 | 20 → 23.5 | 545 → 760 | 29.6 → 39.3 |

The mixed case puts a bold phrase inside each of 48 paragraphs. Parsing through layout was 15 ms in both versions. The old renderer put differently styled fragments on separate rows. [TextCount](TextCount.bend) applies the renderer's visibility test at offsets 0 through 1,024 in 64 px steps. It counts characters in visible runs including spaces and partially visible lines, excluding the toolbar. At the top it counted 330 → 527 characters. The median across the 16 scroll offsets was 472 → 736 (+56%).

The same HTML now requires denser frames. That helps explain the higher paint cost, but does not isolate CPU or memory by cause. The 25 ms scroll maximum and 9.7 MiB increase in median peak RSS on this input remain open. The unchanged embedded-CSS control in 0.9 used 37.6 MiB and scrolled in 10 ms at the median. Profile the visible glyph cache and paragraph storage separately before raising limits.

```sh
bun ../bend/bend2/main.ts experiments/web/TextCount.bend -o build/inline/TextCount
build/inline/TextCount
```

## Native window

Ten alternating pairs of signed app launches in `smoke` mode measured lifetime through four frames and close, without a web request. The median changed from 360 to 355 ms. The first pair took 430 and 770 ms. All nine subsequent 0.9 runs finished in 320–380 ms. The first spike is unexplained. Median peak RSS was 92.2 and 92.4 MiB.

Eight pairs of [KeyTrace](KEYS.md) `field scroll` runs use the same image gallery, an immediate simulated address edit and 120 scroll steps per window. This test uses the block path. It checks for spillover from the inline changes. The test executables also link the offline checks.

| Median unless noted | 0.8 | 0.9 |
| --- | ---: | ---: |
| First frame including setup | 284 ms | 263 ms |
| Immediate first edit | 5.5 ms | 26 ms |
| Edit drawing | 1 ms | 0.5 ms |
| Edit inside Window.frame | 4 ms | 25.5 ms |
| Setup through first edit | 287.5 ms | 284 ms |
| Scroll median / p95 / max | 7 / 9 / 23 ms | 7 / 10 / 30 ms |
| Draw p95 / max | 7 / 12 ms | 8 / 24 ms |
| Window.frame p95 / max | 2 / 20 ms | 2 / 20 ms |
| CPU per process | 2,440 ms | 2,440 ms |
| Peak RSS | 108.4 MiB | 108.7 MiB |

The edit follows the first frame with no intentional delay. Presentation took over 20 ms on three of eight edits in 0.8 and six of eight in 0.9. The median across the combined interval is similar, but this does not resolve the slower edit or prove a cause. Keep this and slow scroll frames open. No 1 s presentation stall appeared in these runs.

In the TSV, `order` is per scenario. App rows report lifetime in `load_ms`. Window rows group setup or input, drawing, presentation and event checks in milliseconds. The edit adds the preceding gap first. A vertical bar separates moves. Medians of sums use each run's total.
