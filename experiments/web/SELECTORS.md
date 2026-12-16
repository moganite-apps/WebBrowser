# Compound CSS selectors and direct children

[Page fidelity](../../vision.txt) on macOS, 0.13.0. The [page worker](Cascade.bend) now matches `.panel_information.icon` on an element with both classes and `#sidenav li.selected > a` on the selected item's immediate link. Both patterns occur in IANA's stylesheet. A link inside a nested menu must keep its own style.

## Behavior

- A [compound](https://www.w3.org/TR/selectors-4/#compound) can combine an optional type or universal selector, one ID, multiple classes and one of `:link` or `:any-link`. Class and ID comparisons preserve case. Each class and link test counts toward [specificity](https://www.w3.org/TR/selectors-4/#specificity-rules).
- [Child](https://www.w3.org/TR/selectors-4/#child-combinators) chains match consecutive parents. At a descendant gap the matcher retries the entire chain at the next ancestor. In `nav > div a`, an intervening inner div cannot hide a qualifying outer div.
- The existing limits remain 128 characters per selector, four compounds, 16 nodes of context and 192 rules. Unsupported states including `:visited`, sibling combinators, attributes and escaped identifiers are skipped. CSS matching finishes before the worker sends rows to the window. Scrolling and image decoding are unchanged.
- This build incorporates the [previous compiler experiment](SCROLL-LANES.md#keeping-the-tests-buildable) for color parsing and property dispatch. This keeps the Bend checker from expanding the same fallback for each prefix. Both sides of the selector replay include this change. Neither uses an experimental scroll patch.

## Verification

[SelectorCheck](SelectorCheck.bend) covers the two IANA patterns in linked and embedded CSS, misplaced or missing parents, malformed selectors, link eligibility, precedence and the existing CSS and external sheet suites. Via loopback, the packaged 0.12.2 helper discarded the two-rule sheet. The new helper produced the same rows as a simple-class control and kept the initial preview byte-identical.

[SelectorBench](SelectorBench.bend) renders two offline fixtures. The Atlas guide and the 72-link list each differed from their control on the old matcher. Both now match the old simple-class PNG byte for byte at 1600 × 1120. The controls use the same HTML with equivalent styles. This checks equivalence within this engine. It does not compare to a different browser. Grid, Flex and the saved news page with an SVG also kept identical PNGs, and the cached photo gallery passed its redraw check.

## Windowless results

16 December 2026, Apple silicon, Bend `48afbdd3`, default thread count. [Raw runs](selector-runs.tsv) include every stall. Times in ms, median per process except p95, which pools individual moves. Open covers local load through first raster. CPU and peak memory cover the whole process. The surface moves 14 CSS px per step, four round trips of 32 steps. The test excludes network, app startup, Metal presentation and input latency.

| Fixture | Open | 128 moves | Move p95 | CPU | Peak RSS MiB | Peak footprint MiB |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Routes, old simple → new compound | 20.5 → 20.5 | 369 → 367.5 | 4 → 4 | 1380 → 1360 | 20.30 → 20.41 | 18.01 → 18.02 |
| Grid | 21 → 21 | 390 → 372 | 5 → 5 | 1435 → 1425 | 20.51 → 20.45 | 18.20 → 18.07 |
| Flex | 20 → 20 | 372 → 365.5 | 4 → 5 | 1400 → 1370 | 20.38 → 20.44 | 18.06 → 18.05 |
| Saved news reply | 38 → 38 | 492.5 → 490.5 | 6 → 6 | 1850 → 1845 | 27.02 → 26.95 | 25.05 → 24.89 |
| Gallery | 31 → 31.5 | 364 → 366.5 | 5 → 5 | 1515 → 1520 | 21.73 → 21.84 | 19.39 → 19.38 |

- `selectorEqual` and `selectorEqualRepeat` rotate three builds over 36 rounds. On the new matcher alone, simple → compound took 20 → 20.5 ms to open, 368.5 → 367.5 ms to scroll and 20.37 → 20.41 MiB peak RSS. Four of 4,608 compound moves exceeded 16 ms, all in the first run, including a 255 ms stall. The second series peaked at 11 ms. The old simple control had one move over 16 ms. The cause remains open.
- `selectorPairs` and `selectorRepeat` alternate the old and new matchers for 24 pairs per unchanged input, reversing the starting order in the repeat. The first series saw peaks of 93 ms on Flex and 60 ms in the gallery with the new matcher, and 180 ms on the old news replay. The repeats peaked at 11, 7 and 26 ms respectively. The news replay starts from serialized rows, bypassing CSS.
- `worker` separately compares the shipping 0.12.2 helper with the new helper, including the compiler changes. Each of 12 pairs per site loads saved HTML and linked CSS over loopback. The IANA and Hacker News replies were unchanged. Median wall time was 10 → 10 and 50 → 40 ms at 10 ms resolution, with 8.20 → 8.08 and 5.94 → 5.83 MiB peak RSS. First IANA calls took 490 → 380 ms. These measurements include process launch. They cannot attribute a speedup to selectors alone.

## Reproduce

Use the [pinned compiler and inputs](GRID.md#reproduce-without-opening-a-window). Build `SelectorsBefore` from a separate copy of `63ea8bb` with `experiments/web/scroll-compiler.patch` applied and the new benchmark file copied in. Use the current tree directly for `SelectorsAfter`. Run from the browser root.

```sh
export BEND_LIB="$PWD/build/hub"
unset BENDRTS
mkdir -p build/svg build/selectors
bun ../bend/bend2/main.ts experiments/web/SelectorCheck.bend -o build/svg/SelectorCheck
build/svg/SelectorCheck
bun ../bend/bend2/main.ts experiments/web/SelectorBench.bend -o build/svg/SelectorsAfter
build/svg/SelectorsBefore guide plain
build/svg/SelectorsBefore guide before
build/svg/SelectorsAfter guide after
cmp build/selectors/plain.png build/selectors/after.png
build/svg/SelectorsBefore list simple dump
build/svg/SelectorsAfter list compound dump
cmp build/selectors/simple.png build/selectors/compound.png
/usr/bin/time -l build/svg/SelectorsBefore list simple time
/usr/bin/time -l build/svg/SelectorsAfter list simple time
/usr/bin/time -l build/svg/SelectorsAfter list compound time
```

For the unchanged inputs use `grid cards time`, `flex cards time`, `current time` and `gallery scroll` with each executable. For the worker comparison, serve local copies of each stylesheet at its original path, then pipe the loopback page URL, newline and saved HTML to `Rede styles`. Site snapshots stay local.
