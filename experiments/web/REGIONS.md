# Memory while painting dense text

On 16 December 2026 we repeated the [table density experiment](TABLE-MEMORY.md) on one Mac. At 800 × 560 points and 2× scale the same 90 cells initially show 378 characters with 18 px vertical padding or 126 with 74 px padding. Neither layout changed. All measurements run in separate processes without opening a window. They exclude network, Metal and presentation.

See [scroll stalls in dense pages](SCROLL.md) for the follow-up on the 82 and 85 ms moves.

## Where the difference appears

[Footprint](Footprint.bend) on [0.10.1](https://github.com/moganite-apps/WebBrowser/commit/732d3c6) stops after 16 moves at each stage. Medians of six process peaks, in MiB.

| Stop | Dense | More padding |
| --- | ---: | ---: |
| Visible glyph runs | 8.95 | 8.37 |
| Positioned commands | 13.41 | 11.59 |
| Separate tree of drawing cells | 20.47 | 13.80 |
| Actual scrolling with toolbar reuse | 24.70 | 17.02 |

The difference grows as commands are copied into screen subdivisions. The separate cell tree is a diagnostic control. The browser already streams cells into the painter. Peak RSS includes earlier stages, worker memory and allocator reuse. These measurements cannot isolate individual allocations or establish a leak.

## Change in 0.10.2

[Regions](Regions.bend) keeps references to runs of up to 64 consecutive 4 × 4 masks and their bounds for one frame. [WebPaint](WebPaint.bend) passes the local masks from styled text and their offsets directly. [View](View.bend) asks for commands only when a region is at most 512 px across. It then uses the existing 64 px cells and tile renderer. Masks crossing boundaries can contribute to every region they touch. Shapes, clips and decorations stay in draw order. The first native frame, 1× rendering, address-only edits and image overlay keep their existing paths.

Each trial used six alternating pairs. Indexing already positioned commands at 128 px saved the most RAM of the first three trials, but CPU through Back rose from 300 to 340 ms. A 256 px trial had a 55 ms move in pair two. Direct placement at 256 px brought the 16-move peak down to 17.59 MiB but CPU rose from 230 to 245 ms. At 512 px the scan visits fewer regions. We chose that version for the longer tests.

## Matched controls

Ten alternating pairs per stop. Median peak RSS in MiB. The short and long scrolls reuse the toolbar. The Back test redraws the entire frame with glyph reuse for 16 moves, visits a second page and restores the first page at its previous offset.

| Stop | Dense 0.10.1 → 0.10.2 | More padding 0.10.1 → 0.10.2 |
| --- | ---: | ---: |
| First page draw | 12.80 → 11.41 | 9.59 → 9.26 |
| 16 moves | 25.09 → 18.38 | 16.96 → 15.25 |
| 128 moves | 30.29 → 23.33 | 22.08 → 20.50 |
| Through Back | 25.91 → 19.34 | 18.43 → 16.36 |

All ten pairs used less peak memory at every stop on both inputs. Over 128 moves the dense page saved 6.96 MiB. The control also saved 1.58 MiB, so the density gap fell from 8.21 to 2.83 MiB. The dense median total for the 128 moves fell from 383.5 to 353 ms, with p95 / max per move of 4 / 17 → 3 / 4 ms and median process CPU of 1825 → 1805 ms. The short trace used 230 → 235 ms of CPU. On the spaced input the median page start and Back each rose by 0.5 ms, with unchanged p95 and a median paired difference of zero for both.

## Navigation and speed

Each series alternates 20 pairs per input in standalone StyleBench. Page start includes parsing, layout and first draw after font preparation. Scroll pools 320 moves per input and version. Peak RSS and process CPU include visiting a second page and going Back. Values show 0.10.1 → 0.10.2. Times are milliseconds. Each triplet gives median / p95 / maximum.

| Input | Peak RSS (MiB) | CPU | Page start | Scroll | Back |
| --- | ---: | ---: | ---: | ---: | ---: |
| Table | 26.01 → 19.16 | 395 → 405 | 12 / 16 / 20 → 12.5 / 19 / 20 | 4 / 7 / 12 → 4 / 7 / 31 | 9 → 8.5 |
| Inline paragraphs | 38.05 → 23.68 | 560 → 535 | 15 / 20 / 25 → 14.5 / 21 / 24 | 7 / 13 / 20 → 6 / 11 / 18 | 15 → 14 |
| Flex column | 36.57 → 22.81 | 530 → 565 | 14.5 / 18 / 18 → 14 / 18 / 21 | 7 / 11 / 14 → 7 / 13 / 21 | 16 → 15 |

The first series lowered peak RSS in all 60 pairs. A 31 ms table move occurred in pair eight, when both versions took longer across the three inputs. Flex scroll p95 rose by 2 ms. A second series reversed the starting order and spaced processes by 120 ms. Both series are retained.

| Repeat | Peak RSS (MiB) | CPU | Page start | Scroll | Back |
| --- | ---: | ---: | ---: | ---: | ---: |
| Table | 26.15 → 19.16 | 330 → 330 | 14 / 14 / 15 → 13.5 / 15 / 15 | 3 / 4 / 4 → 3 / 4 / 8 | 7 → 7 |
| Inline paragraphs | 37.85 → 23.70 | 470 → 465 | 17 / 18 / 18 → 17 / 17 / 18 | 6 / 6 / 7 → 5 / 6 / 49 | 12 → 11 |
| Flex column | 36.76 → 23.01 | 460 → 450 | 16 / 17 / 29 → 16 / 17 / 17 | 6 / 7 / 9 → 5 / 6 / 12 | 12 → 11 |

All 120 navigation pairs used less peak RAM. Across both series the median paired change in page start was zero on all three inputs. The 16 moves together took less time in 31 of 40 table pairs, 35 inline pairs and 32 flex pairs. The repeat included 36 and 49 ms moves in one inline run.

To check for recurring stalls, we also ran 12 pairs of 128 moves per input with toolbar reuse. Median total time fell from 426 to 388 ms for tables and 787 to 738.5 ms for paragraphs. Table p95 / max went from 6 / 29 to 5 / 31 ms and paragraph p95 / max from 9 / 82 to 10 / 85 ms. Across 3,072 moves per version, 16 exceeded 16 ms before and 17 after. The typical trace is faster, but occasional long frames on both builds remain unresolved. The measurements do not establish what caused them.

## Visual and input checks

[RegionCheck](RegionCheck.bend) compares every visible pixel against the independent renderer with clipped, layered masks across region boundaries, negative scroll offsets and partial edges. [CoverageCheck](CoverageCheck.bend) passed at 1× and 2× and all 17 table positions. Both [TableCheck](TableCheck.bend) PNGs matched 0.10.1 byte for byte. Offline CSS, links, inline and flex flow, images, navigation, focus, resizing, continuous typing, selection and caret checks also passed.

[Gallery measurements](region-gallery.tsv) use [Replay](Replay.bend) in field mode with captured PNG and JPEG tiles and the offline checks linked. The two sets of six alternating pairs reverse the starting order. `Prior` is 0.10.1 and `Checks` is 0.10.2. Each process draws the home page, edits the address, opens the saved gallery, scrolls 120 times and checks every final pixel against a fresh draw. Times combine update and draw and omit the 12 ms between moves. Median peak RSS fell from 26.26 to 22.95 MiB. Median CPU was 2140 → 2145 ms. Of 1,440 moves per version, the median was 5 ms and p95 was 9 ms on both. The maximum went from 29 to 57 ms in the first set and 66 to 42 ms on repeat. These checks measure the renderer on this Mac. They do not predict phone memory usage or native input-to-display latency.

## Reproduction

Use the same [Bend checkout, UniiBots and prepared fonts](BROWSING.md#reproduce) on both revisions. Copy only [Footprint.bend](Footprint.bend) into the 0.10.1 source tree for the earlier diagnostic build. Run from each browser root. The two independent visual checks below run on 0.10.2.

```sh
export BEND_LIB="$PWD/build/hub"
mkdir -p build/ink build/table
for name in Footprint StyleBench; do
  bun ../bend/bend2/main.ts "experiments/web/$name.bend" -o "build/ink/$name"
done
for input in table spaced; do
  for stop in glyphs commands bins first strip long back; do
    /usr/bin/time -l build/ink/Footprint "$input" "$stop"
  done
done
for input in table inline column; do
  /usr/bin/time -l build/ink/StyleBench "$input"
done
for name in RegionCheck CoverageCheck; do
  bun ../bend/bend2/main.ts "experiments/web/$name.bend" -o "build/ink/$name"
  "build/ink/$name"
done
```

[Raw measurements](region-runs.tsv) preserve process order within each series, reversing order every other round. `Before` and `Stable` use 0.10.1. `Batches`, `Small` and `Half` index positioned masks at 256, 128 and 512 px. `Direct` and `Wide` use local masks at 256 and 512 px. `paired` compares `Before` and `Wide` with Footprint. `final` compares `Stable` and `New` with standalone [StyleBench](StyleBench.bend). `repeat` is the second StyleBench series. `sustained` runs Footprint with the `long` stop on `table` and `inline`. The older `commands` and `bins` stops always build the diagnostic paths, even on the new version.

Peak RSS is in bytes. Process CPU is user plus system time. Both CPU and wall clocks from macOS `/usr/bin/time -l` have 10 ms resolution. Internal clocks use integer milliseconds. Dashes mean unmeasured. Vertical bars separate moves. Percentiles use nearest rank. All outliers are included.
