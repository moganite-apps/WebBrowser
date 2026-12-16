# Memory cost of tables and visible text

The [first table comparison](TABLES.md#paired-measurements) showed a 9.1 MiB increase in median peak RSS for a timetable with 90 cells. Those versions painted different amounts of text on the same screen. This follow-up measures the two effects separately on one Mac.

For the next experiment, see [memory while painting dense text](REGIONS.md).

## What changed the peak

Use [TableTrace](TableTrace.bend) and [StyleBench](StyleBench.bend) at 800 × 560 logical pixels including the toolbar, at 2×. Each stop starts a fresh process. Figures are median peak resident MiB through that stop, six runs each. They include earlier work. Subtracting columns does not give individual allocation sizes.

| Renderer and input | Initial characters | Layout | Glyphs | Commands | Bins | First draw | 16 moves | Through Back |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 0.9.3 stacked | 126 | 5.00 | 6.52 | 7.08 | 7.95 | 9.48 | 16.43 | 18.16 |
| 0.9.3 one column | 126 | 5.00 | 6.52 | 7.09 | 8.16 | 9.45 | 16.52 | 17.70 |
| 0.10.0 one column | 126 | 6.02 | 7.45 | 8.03 | 9.09 | 10.17 | 17.21 | 18.41 |
| 0.10.0 three columns with more padding | 126 | 5.69 | 7.05 | 7.73 | 8.64 | 9.99 | 16.94 | 18.34 |
| 0.10.0 three columns | 378 | 5.69 | 7.94 | 9.18 | 11.15 | 13.59 | 25.38 | 27.14 |
| 0.9.3 stacked with less padding | 365 | 4.98 | 7.20 | 8.30 | 10.26 | 12.48 | 24.27 | 25.38 |

- **Structure.** With the original HTML, layout increased by 0.69 MiB. As a second check, the same one-column HTML on both versions keeps the same number of visible characters at all 17 positions. Layout increased by 1.02 MiB and the peak through Back by 0.71 MiB. This control uses 90 rows instead of 30. The line positions agree, though link underline endpoints differ slightly.
- **Density.** Changing only vertical cell padding from 74 to 18 px on 0.10.0 keeps the same 30 rows, three columns, 30 links, text, font and layout peak. The initial visible character count triples and the peak through Back increases by 8.80 MiB. Conversely, tightening the old stack to 20 px lines with zero vertical padding raises its peak by 7.22 MiB even without a table algorithm. Density explains most of the observed increase. These controls overlap, so their differences cannot be added.
- **Scope.** Character counts include internal spaces and partially visible lines. Positions and clipping vary across inputs. The 16-move stop uses the browser's toolbar reuse. The Back trace independently draws the entire frame with glyph reuse on each move, then visits another page and restores the previous offset. No network, window, Metal presentation or application startup is timed.

## Changes in 0.10.1

[WebPaint](WebPaint.bend) shares local glyph coverage when another visible run within the next six entries has the same text, face, size, line height and foreground. The scale is constant within a frame. Position, link target, decorations and backgrounds stay independent. The renderer keeps the original indices for next-frame reuse. The search is bounded and retains no new cache across frames.

[View](View.bend) paints full frames on the existing 2× fast path as each 64 px cell becomes available. The 16 tiles in a cell run sequentially. Distinct quadrants can still run concurrently. The initial native frame, 1× path and partial address edits keep their previous rasterizers.

Streaming alone barely affected the dense peak through Back (26.84 → 26.82 MiB). Six-pair trials of repeated glyphs alone (27.52 → 26.53) and streaming with sequential tiles (27.37 → 26.38) motivated the combined test. Each trial has its own control. Do not sum their differences.

## Combined result

Ten pairs per stop compared 0.10.0 with both changes enabled. Each cell shows the median peak in MiB, before → after. Scroll and Back have different draw paths as described above.

| Input | Glyphs | First draw | 16 moves | Through Back |
| --- | ---: | ---: | ---: | ---: |
| Three columns | 7.89 → 7.16 | 13.25 → 12.83 | 25.63 → 24.74 | 27.10 → 26.28 |
| More padding | 7.06 → 6.64 | 9.95 → 9.59 | 16.84 → 17.07 | 18.45 → 18.10 |
| One column | 7.45 → 6.95 | 10.17 → 9.77 | 17.21 → 17.47 | 18.41 → 18.45 |

On the dense input, 9 of 10 pairs used less peak RAM through scrolling and 8 of 10 through Back. CPU fell from 270 to 245 ms for the scroll trace and 345 to 320 ms through Back. Toolbar reuse kept median / p95 / maximum at 3 / 3 / 4 ms per move. The sparse controls showed small increases after scrolling. Sharing helps repeated labels such as times and destinations. Other pages may contain few matches.

The dense trace through Back had a 20 ms first draw in pair two (14 ms before paint, 6 ms paint). The other nine took 10–11 ms. The 0.10.0 maximum was 12 ms. The result includes a 23 ms move on the 0.10.0 spaced input. All runs are retained.

## Final comparison

Twenty alternating pairs per input used standalone StyleBench, including navigation and Back. All cells show 0.10.0 → 0.10.1. Values are medians unless noted. Scroll pools 320 moves per input and version. Page start includes parsing, layout and drawing after font preparation.

| Input | Peak RSS (MiB) | CPU (ms) | Page start median / p95 / max (ms) | Scroll median / p95 / max (ms) | Back (ms) |
| --- | ---: | ---: | ---: | ---: | ---: |
| Three columns | 26.99 → 26.04 | 330 → 300 | 11 / 12 / 23 → 10 / 11 / 20 | 3 / 4 / 5 → 3 / 4 / 6 | 8 → 7 |
| Inline paragraphs | 38.76 → 38.15 | 475 → 440 | 13.5 / 14 / 14 → 13 / 13 / 13 | 5 / 6 / 6 → 5 / 6 / 6 | 13 → 12 |
| Flex column | 38.16 → 36.81 | 460 → 430 | 13 / 14 / 14 → 12 / 13 / 13 | 5 / 6 / 7 → 5 / 6 / 7 | 13 → 11.5 |

All 20 table pairs used less peak RAM, as did 13 inline pairs and 18 flex pairs. The two slowest table openings were the first pair, 15 + 8 ms before and 14 + 6 ms after. One 6 ms scroll exceeded the previous maximum by 1 ms. The table still shows three times as many initial characters as the stack. Most of the memory cost remains.

## Reproduce without opening a window

Prepare the [pinned compiler, packages and fonts](BROWSING.md#reproduce). For the controls copy this revision's `StyleBench.bend` and `TableTrace.bend` into separate source copies of [0.9.3](https://github.com/moganite-apps/WebBrowser/commit/8fc4819) and [0.10.0](https://github.com/moganite-apps/WebBrowser/commit/eb62529). The checks use the current tree. Run each binary from the browser root.

```sh
export BEND_LIB="$PWD/build/hub"
mkdir -p build/table-cost build/table
for name in TableTrace StyleBench CoverageCheck TableCheck; do
  bun ../bend/bend2/main.ts "experiments/web/$name.bend" -o "build/table-cost/$name"
done
build/table-cost/CoverageCheck
build/table-cost/TableCheck
for input in table single spaced; do
  for stop in count layout glyphs first strip back check; do
    /usr/bin/time -l build/table-cost/TableTrace "$input" "$stop"
  done
done
for input in table inline column; do
  /usr/bin/time -l build/table-cost/StyleBench "$input"
done
```

- [Raw runs](table-memory.tsv) list execution order within each series. Order reverses every other round. Peak RSS is in bytes. CPU is process user plus system time. Process wall and CPU times use the 10 ms resolution of macOS `/usr/bin/time -l`. Internal clocks use integer milliseconds. Dashes mean unmeasured. Vertical bars separate 16 moves. Percentiles use nearest rank.
- `stages` uses the 0.9.3 renderer (`Flat`) and 0.10.0 (`Grid`). `table` is the original HTML. `single` puts each cell in its own row. `tight` is the dense 0.9.3 control. `spaced` increases vertical padding. `count` reports all 17 positions. `commands` and `bins` measure the original intermediate trees and only apply to the old pipeline.
- `stream`, `reuse` and `serial` are preliminary trials. `Stream` fuses partitioning and painting with parallel tile dispatch. `Reuse` shares glyphs alone. `Serial` fuses partitioning and painting with sequential tiles. `matched` uses TableTrace with both changes (`Both`). `final` uses the standalone StyleBench on 0.10.0 (`Baseline`) and 0.10.1 (`Final`).
- [CoverageCheck](CoverageCheck.bend) independently rasterizes every visible line and compares all visible pixels at 17 table offsets. It exercises equal labels with different faces, colours, sizes, line heights, links and decorations at 1× and 2×. The wide and narrow [table samples](TableCheck.bend) match 0.10.0 byte for byte. Offline checks passed for CSS, inline and flex layout, images, history, focus, resizing and address edits. A windowless [gallery replay](Replay.bend) with saved PNG and JPEG tiles finished 120 moves and matched a fresh final draw.
