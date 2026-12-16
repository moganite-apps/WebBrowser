# Memory, launch and input on macOS

This follows [the inline experiment](INLINE.md). Measurements are from one Mac. [Raw runs](cost-runs.tsv) include slow frames. Times are whole milliseconds from Bend and 10 ms increments from `/usr/bin/time -l`. CPU adds user and system time. RSS is peak resident memory for one process. Tables use medians and nearest-rank p95. No page fetch or decode is timed here.

## Why the text uses more memory

[TextTrace](TextTrace.bend) uses the same 800 × 560 pt viewport and 2× scale as the [0.9 test](StyleBench.bend). The old 0.8 renderer split the styled words onto different rows. To isolate density on **one** renderer, change only paragraph line height (29 → 49 px), document length (48 → 24 paragraphs) or the presence of bold runs. Each cell is a separate stopping point, six processes per case. These peaks include all earlier work, so differences are not direct measurements of individual allocations.

| Input | First visible characters | Layout | Glyphs | Commands | Bins | First raster | 16 moves |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Mixed | 527 | 5.4 | 8.4 | 10.5 | 13.4 | 17.0 | 41.1 |
| More line spacing | 391 | 5.4 | 8.1 | 9.5 | 11.8 | 14.2 | 32.0 |
| Half the document | 527 | 5.0 | 7.9 | 9.9 | 13.1 | 16.4 | 40.6 |
| No bold runs | 537 | 4.8 | 7.9 | 9.9 | 12.9 | 16.3 | 40.4 |

Memory in MiB. Character counts include spaces within runs and partially visible lines. These counts describe the first viewport. The 56% increase in 0.9 came from comparing the median character count across 16 scroll offsets in each version. The shorter fixture renumbers its paragraph suffixes and has the same initial character count. Keeping 48 paragraphs but showing fewer characters cut the peak by 9.1 MiB. Halving document length saved 0.5 MiB. This supports density as the main contributor on this fixture. It does not establish a per-character cost.

Dropping cached glyphs saved 2.6 MiB on mixed text, but increased median process CPU from 590 to 1,050 ms and median scrolling from 8 to 11 ms. Keep the glyphs. The old path also kept the entire previous image alive until drawing finished, even when only the toolbar survived. [View](View.bend) now keeps the top 52 points before rasterization and releases the old body. The existing seam operation shares whole quadrants, splitting only at the boundary. This path runs only when the toolbar and geometry match. Address-only edits still need the old page.

## The 770 ms launch

The [original observation](inline-runs.tsv) measured a signed app through four submissions and exit. The time report file's creation and modification times bracketed about 782 ms, then 365 ms for the next launch. The first matching macOS activity from the app (a TCC request) appeared about 435 and 9 ms after file creation. From that activity to the end was about 348 and 356 ms. These are approximate boundaries from local timestamps. The first log is not a timestamp for entry into Bend. The log also recorded an ad hoc signature check, but did not time a blocking check. We cannot attribute the pause to a specific service.

Six byte-identical copies of the signed 0.9 app took 540–690 ms on first execution (median 560 ms) and 290–330 ms on immediate relaunch (315 ms). The already used app took 300 ms at the median. Each new copy was slower on first use. Creating copies is outside the clock.

[StartTrace](StartTrace.bend) repeated the comparison with a separate test executable after 12 s pauses. Across six copies, median process time was 555 → 340 ms, while entry through window close took 333 → 325.5 ms. The median residual outside those clocks was about 220 → 12.5 ms. That interval also includes teardown and clock rounding. The first use of the original test executable had a 237 ms residual too. Repeated use matters more than waiting 12 seconds in this sample.

The slowest traced launch took 930 ms. About 351 ms fell outside the trace and 323 ms inside the first `Window.frame`. Both delays can occur together. The 770 ms case has no internal frame timings. Keep both observations, and do not shift work into startup to conceal an input delay.

## The 26 ms first edit

Eight runs per condition with the same 0.9 binary. The timer starts just before sending the simulated key and stops after the window returns and events are checked. It excludes any intentional gap. Printing happens after close. The event is synthetic, so this is not human key-to-display latency.

| Path | Gap (ms) | Draw (ms) | Window.frame (ms) | Whole edit (ms) |
| --- | ---: | ---: | ---: | ---: |
| Resubmit old image | 0 | 0 | 2 | 2 |
| Draw field, discard it, resubmit old image | 0 | 1 | 22.5 | 23 |
| Draw and submit field | 0 | 0.5 | 22.5 | 23 |
| Redraw whole frame | 0 | 4 | 23 | 26.5 |
| Edit after a pause | 65.5 | 1 | 24 | 24 |
| Edit after one idle frame | 20.5 | 0.5 | 21.5 | 22.5 |

Redrawing and discarding the result reproduced the delay with the original pixels. Waiting or submitting an idle frame did not eliminate it. The [runtime](https://github.com/bendlang/bend/blob/48afbdd350767bbe9ca69c0ee21efcd7d8ff11f1/bend2/effs/window.c) can expand the memory mapped for Metal, waits for completion and services window events during the call.

Separate macOS stack samples over both submissions found more samples in Metal's `waitUntilCompleted` with a field draw (32) or a discarded draw (44) than with a repeat (4). At most two samples per process were in `nextDrawable`. Profiling slowed these runs substantially. The stacks cover startup too, and cannot prove a specific allocation, drawable or driver cause. They are excluded from the timing series. Keep partial field drawing, with no artificial delay or warm-up. The presentation cost is still open.

## Verification in 0.9.1

The final comparison alternated the previous and new paths in the same test executable, eight pairs per document. The executable also links the offline checks and has higher baseline RSS than the stage probe above. Compare paths within a series. Scroll figures pool 128 steps per path and input.

| Input | Peak RSS (MiB) | CPU (ms) | Scroll median / p95 / max (ms) |
| --- | ---: | ---: | ---: |
| Mixed | 48.8 → 45.0 | 605 → 600 | 8 / 13 / 20 → 8 / 9 / 11 |
| More line spacing | 39.2 → 36.6 | 420 → 430 | 5 / 6 / 7 → 5 / 6 / 7 |
| Half the document | 48.1 → 45.2 | 580 → 585 | 8 / 9 / 9 → 8 / 10 / 11 |
| No bold runs | 47.3 → 44.2 | 560 → 565 | 8 / 9 / 10 → 8 / 9 / 10 |

All 32 pairs used less peak memory. CPU and slow frames varied. [Pixel checks](TextTrace.bend) compared all visible pixels against fresh full redraws after each of 64 moves. [Image and toolbar checks](KeyCheck.bend) passed at 800 × 560 and 381 × 297 pt, at both scales. The wide and narrow inline captures matched 0.9 byte for byte. Offline HTML, CSS, delayed sheets, history and flex checks passed.

Six alternating pairs of [native gallery traces](KEYS.md), each with 120 moves, compared 0.9 → 0.9.1. Median peak RSS was 108.7 → 106.5 MiB, CPU 2,555 → 2,460 ms and scroll median / p95 / max 8 / 11 / 22 → 7 / 10 / 15 ms. First frame including setup was 245.5 → 248 ms. The immediate edit was 25.5 → 26.5 ms. The patch does not address the first key.

Across 24 pairs of locally signed apps, lifetime through four frames and exit was 320 → 330 ms (p95 360 → 350, max 360 → 790). CPU was 215 → 220 ms and RSS 92.2 → 92.0 MiB. The new app was slower in 15 pairs, tied in four and faster in five. The first 0.9.1 launch again spent about 449 ms before its first logged activity, versus 25 ms on relaunch. Across all pairs, medians before that activity were 21 → 21.5 ms. Most of the typical difference came later, after app check-in (266.5 → 277.5 ms through report completion). This interval includes idle frames and exit. A small launch regression remains possible even though the new path needs an existing toolbar and a changed page. Keep the memory saving and track both launch intervals separately.

## Reproduce

Use the [pinned build and fonts](BROWSING.md#reproduce). Run from the repo root on a 2× display. The window traces need to stay visible and undisturbed. Each invocation opens and closes its own window.

```sh
export BEND_LIB="$PWD/build/hub"
mkdir -p build/cost
bun ../bend/bend2/main.ts experiments/web/TextTrace.bend -o build/cost/Text
bun ../bend/bend2/main.ts experiments/web/StartTrace.bend -o build/cost/Start
for page in inline loose short styled; do
  for stop in layout glyphs commands bins first cached fresh strip check; do
    /usr/bin/time -l build/cost/Text "$page" "$stop"
  done
done
for path in smoke field repeat discard gap one full; do
  /usr/bin/time -l build/cost/Start "$path"
done
```

- `mem` records the initial 192 stage probes. `final` compares `cached` (old image retained) and `strip` (toolbar only). `fresh` keeps the old image and drops the glyph cache. All three retain the toolbar. `check` times are excluded. `work_ms` follows layout. It includes the initial draw for scroll runs.
- `launch` uses the 0.9 app, `native` the timed executable. Use `ditto` to make a new copy for each trio. Run it twice, plus the original once, alternating the original between first and last position. The original timed executable itself was new in trio one. The stage probes measured [the preceding renderer](https://github.com/moganite-apps/WebBrowser/commit/ae7816f6a9c8d30d61bb5f14b50f804fc8747292). The current `cached` and `fresh` controls preserve the old whole-image lifetime. `keys` rotates the six paths. `app` and `gallery` compare releases in alternating order, 0.9 first in odd pairs. Use the existing [gallery setup](FRAMES.md#checks-and-reproduction).
- `inside_ms` runs from the first Bend clock through close. `gap_ms` includes the three idle submissions in smoke mode. In gallery rows, `initial_ms` includes setup. Moves are separated by vertical bars, with input, draw, presentation and event checks for gallery moves. Dashes mean unmeasured. Local timestamp cross-checks use the time report file boundaries and the first matching app activity and completed check-in in the macOS log. Only relative intervals are retained.
