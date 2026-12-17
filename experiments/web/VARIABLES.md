# CSS variables and opaque OKLCH

The [stage 3 rendering work](../../vision.txt) now covers a common way for a site to share colors, spacing and column definitions across responsive layouts. The saved IANA stylesheet defines its text and link colors in `:root`, then uses `var()` to refer to two OKLCH values. Its spacing aliases also occur past the previous 64-declaration cutoff.

## How it works

- [Cascade](Cascade.bend) recognizes a standalone `:root` component with pseudo-class specificity. A rule with just that selector can hold 96 declarations within the existing 4,096-character limit. Ordinary rules and inline styles retain 64. Existing document, selector and [media](MEDIA.md) budgets still apply.
- [Declarations](Declarations.bend) preserves case in custom names and keeps references in source order. [StyledHtml](StyledHtml.bend) selects matching declarations for this element and width, including linked and inline styles. Priority applies independently to the definition and to its consumer.
- [Variables](Variables.bend) resolves aliases on the declaring element. A child can override a value without changing a previously inherited alias. Siblings start from the same parent. Only elements with definitions build a new table. Each scope considers up to 96 local definitions and retains at most 128 entries including inherited and shadowed names. Local entries come first.
- A complete value can be a reference such as `padding: var(--inset, 8px 12px)`. The worker dispatches the substituted value through the same property and shorthand parsers as literal CSS. A missing reference can use a fallback. A defined value with the wrong type suppresses earlier declarations and uses the engine's normal default for that property. A dependency cycle invalidates all its members.
- Each alias can use one reference and a literal fallback. Follow at most 16 alias edges per definition. A consumer can chain five nested fallback calls. [Calculations](CALC.md) accept variables as individual numeric operands. General string expansion, token concatenation, substitution in other functions or lists, escaped identifiers and registered properties remain unsupported. This covers a subset of [CSS Custom Properties](https://www.w3.org/TR/css-variables-1/).
- [OKLCH](Oklch.bend) supports opaque CSS colors with lightness and chroma as numbers or percentages, and hue as a number or degrees. It uses the [OKLab transform](https://bottosson.github.io/posts/oklab/#converting-from-linear-srgb-to-oklab) and the [sRGB transfer function](https://www.w3.org/TR/css-color-4/#color-conversion-code). The renderer clips channels to 8-bit sRGB. Alpha, other hue units and perceptual gamut mapping remain open.
- Names and definitions stay in the CSS helper. The window receives the same [shared style and row format](SHARING.md). No extra work is scheduled while scrolling or switching between prepared widths.

## Verification

[VariableCheck](VariableCheck.bend) covers inheritance, local overrides, case, aliases, cycles, importance, typed fallbacks, declaration budgets, external CSS, width-specific previews and primary colors. It compares the complete viewport and all link targets and rectangles against literal CSS across six guide steps and seven list steps, including returns. The scanner tests put braces inside comments, straddle both input limits and close an inactive group before a valid one. The suite also checks incremental scrolling against full rasterization and runs [MediaCheck](MediaCheck.bend).

[VariableBench](VariableBench.bend) applies one theme to seven guide links and another to a list of 72 links. The guide has section-specific backgrounds, inherited text, and different insets below 481 px. On 0.14.1 the themed guide differed from its literal control at all three capture widths. The new guide PNGs match that control exactly at 380, 560 and 800 CSS px at 2×. The settled 72-link PNG at 800 px is identical too. This measures equivalence inside the browser. No Chrome comparison is implied.

In a local replay of IANA the CSS worker changed the text from black to `#56564f` and the links from default blue to `#2e7dca`. The header picked up `#ebeff1`. The old worker with those colors supplied as literals produced the same 4,953 bytes as the new worker with the original stylesheet (previously 4,615 bytes). The header still paints behind separate text blocks. Continuous backgrounds across block margins remain open. A [later replay](CALC.md) covers the site's calculated heading sizes. Hacker News stayed byte-identical at 37,160 bytes. Both saved documents matched their respective controls pixel for pixel, including all 36 and 112 link destinations and hit boxes at 800, 299, 300, 380, 560, 750, 751 and back to 800 px.

In a separate loopback run the packaged 0.15.0 helper applied an embedded visibility variable at 380 px. The test widened to 800 px before a linked sheet with a two-column variable arrived, then switched back to 380 and 800 px. There was one request each for HTML and CSS.

## Apple silicon replay

16 December 2026, Bend `48afbdd3`, default thread count, 0.14.1 (`794a614`) → 0.15.0. [Raw runs](variable-runs.tsv) include earlier attempts and every slow step. Processes alternate order in successive pairs. Times are in ms. Peak RSS and peak footprint are separate high-water marks in MiB from `/usr/bin/time -l`. Medians summarize processes. Percentiles and maxima use all the steps for that case.

### External stylesheets

The helper timings include process launch, local HTTP, stylesheet work and serialization. The OS timer has 10 ms resolution. Each site uses the same saved inputs in each build. The earlier prototype (`varTrial`) resolved every definition by scanning the entire set and lacked OKLCH. The next build (`varWorker`) retained priority order and searched only for references. It produced the new colors but took 30 ms against a 20 ms baseline on IANA. The final scanner (`scanWorker`) stops at the first of 128 closing braces outside comments or 32,768 source characters. It passes each block directly to the existing conditional group parser. This saves processing the remaining rules of the large IANA sheet.

| Site | Time | CPU | RSS | Footprint | Instructions (millions) |
| --- | ---: | ---: | ---: | ---: | ---: |
| IANA | 20 → 20 | 20 → 20 | 8.20 → 8.04 | 5.55 → 5.34 | 245.68 → 261.44 |
| Hacker News | 60 → 60 | 50 → 50 | 6.21 → 6.23 | 3.56 → 3.50 | 745.30 → 743.00 |

These are 16 pairs per site with the packaged helpers. IANA's additional declarations and colors still require 6.4% more instructions. Equal time medians at this resolution cannot exclude a smaller delay. The two peak footprint medians decreased. Hacker News RSS increased by 0.02 MiB.

### Windowless rendering

Open covers parsing or decoding through the first CPU raster after loading fonts. Prepare includes all responsive profiles and the next raster in the 72-link replay. The application runs the CSS work in a helper. The timed replay includes it in-process. Each saved site uses the same completed response in both executables, including the new colors for IANA. The other controls use identical input. Each scroll covers 128 steps of 14 CSS px. The resize test measures four changes of width separately. No window activation, network latency or Metal presentation enters these frame timings.

| Fixture | Open | Prepare | Step total | Step p95 | Max | CPU | RSS | Footprint |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 72 links, literals → variables | 22 → 22 | 26.5 → 27 | 481.5 → 459.5 | 6 → 6 | 27 → 11 | 1725 → 1695 | 23.27 → 22.74 | 20.47 → 19.9 |
| 72 links, same literals | 22 → 23 | 26 → 26.5 | 449 → 479.5 | 5 → 6 | 10 → 26 | 1675 → 1740 | 22.89 → 23.23 | 20.08 → 20.36 |
| IANA | 17 → 16.5 | — | 338.5 → 349.5 | 4 → 5 | 6 → 34 | 1325 → 1350 | 20.63 → 20.32 | 18.47 → 18.16 |
| Hacker News | 39.5 → 39 | — | 578 → 612.5 | 7 → 7 | 22 → 11 | 2060 → 2140 | 27.37 → 27.24 | 25.2 → 25.03 |
| Grid | 22 → 23 | — | 433 → 448 | 5 → 5 | 8 → 12 | 1585 → 1610 | 20.83 → 21.2 | 18.07 → 18.34 |
| Gallery | 32 → 33 | — | 427 → 442.5 | 6 → 5 | 16 → 23 | 1770 → 1790 | 22.14 → 22.23 | 19.39 → 19.47 |
| Four resizes | 29 → 29.5 | — | 59.5 → 64 | 21 → 21 | 21 → 25 | 295 → 290 | 20.05 → 19.81 | 17.47 → 17.18 |
| News and SVG | 43 → 40 | — | 607.5 → 608 | 8 → 8 | 19 → 46 | 2100 → 2145 | 26.99 → 27.17 | 24.74 → 24.89 |

The table covers ten fresh pairs per fixture (`scanFrame`). The themed list held its first paint and scroll p95. Preparing the other widths took another 0.5 ms in the median. Some unchanged controls moved in the opposite direction, including +1 ms opening Grid and the gallery and +0.37 MiB peak RSS on Grid. The largest movement was 46 ms in the SVG replay. An earlier eight-pair trial (`varFrame`) recorded 164 ms there and 93 ms on resize. Neither repeated in the final series. These finite sweeps do not rule out stalls.

### Same renderer, actual site changes

The macOS package reuses the 0.14.1 window executable and image helper. Its application machine code and image helper hashes match. Only the CSS and network helper changed. To separate changes in rendered content from noise between separately compiled, all-in-one benchmarks, `sameRenderer` uses one 0.14.1 replay executable with each version's actual helper response. Hacker News is an identical-input control. The IANA pair changes text, link and header colors. There are 16 pairs per site.

| Fixture | Open | Prepare | Step total | Step p95 | Max | CPU | RSS | Footprint |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| IANA | 16.5 → 17.5 | — | 351 → 363 | 5 → 5 | 10 → 64 | 1315 → 1375 | 20.45 → 20.55 | 18.33 → 18.39 |
| Hacker News | 42 → 42 | — | 633 → 625.5 | 10 → 8 | 20 → 25 | 2180 → 2155 | 27.3 → 27.04 | 25.13 → 24.87 |

The new IANA content costs about 0.1 MiB peak RSS and 12 ms more across 128 scroll steps. Only pair 5 produced steps over 16 ms on that page, including 64 and 56 ms at steps 96 and 97. In ten additional IANA pairs (`headerRepeat`), the two positions took at most 4 ms each. The updated page's slowest step was 10 ms. Median open was 15 ms and p95 was 4 ms in both builds on that repeat. Total scrolling still took 292 → 307.5 ms and peak RSS was 20.00 → 20.09 MiB. The extra work of rendering the styled page is measurable. The spikes did not repeat at that position. These runs cannot establish the source of the pause.

## Reproduce

Use the [existing compiler, dependencies and fonts](MEDIA.md#reproduce) in both trees. For the benchmark on `794a614`, copy only `VariableBench.bend` and the test fixture refactor in `SelectorBench.bend` from the updated tree. Leave the old engine intact. Use a separate output directory per build or save each PNG before the following run.

```zsh
unset BENDRTS
mkdir -p build/media build/selectors build/svg
for name in VariableCheck VariableBench Fetch; do
  bun --smol ../bend/bend2/main.ts "experiments/web/$name.bend" -o "build/svg/$name"
done
build/svg/VariableCheck
build/svg/VariableBench resize media check
build/svg/VariableBench atlas literal control
build/svg/VariableBench atlas theme themed
for w in 380 560 800; do
  cmp "build/media/control-$w.png" "build/media/themed-$w.png"
done
for args in "width settled time" "tokens settled time" "resize media short" "grid cards time" "gallery scroll" "current time"; do
  /usr/bin/time -l build/svg/VariableBench $=args
done
```

Use the [loopback procedure](SELECTORS.md#reproduce) with identical local copies of the HTML and stylesheets. Run `build/svg/VariableBench saved site.reply site` for three sizes and `build/svg/VariableBench compare old.reply new.reply` for unchanged inputs. For the saved-site timing, put the same completed reply at `build/svg/prior.reply` in each test directory and use `prior time`. The IANA literal control replaced references to text, background, chrome, link, base font size and extra-small spacing with `#56564f`, `#ebeff1`, `#ebeff1`, `#2e7dca`, `16px` and `10px`, respectively. The real page snapshots stay local.
