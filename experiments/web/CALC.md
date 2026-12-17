# Calculated CSS sizes

[Stage 3](../../vision.txt) now covers a heading pattern in the saved IANA stylesheet. With a 16 px base, `calc(var(--font-size-base) * 1.4)` gives 22.4 px through a viewport width of 1,000 px. Above it the factor is 1.8. The browser rounds those sizes to 22 and 29 px. The corresponding `h2` sizes are 19 and 24 px. Previously both widths used 32 and 24 px.

## Scope

[Declarations](Declarations.bend) computes constants while reading a rule. Formulas containing `var()` wait for the matched element's [bindings](VARIABLES.md) at the applicable width. Invalid literals are ignored. A failed substitution masks the previous declaration as in the existing [computed-value path](https://www.w3.org/TR/css-variables-1/#invalid-variables). Only the resolved style fields reach the window. Scrolling never evaluates formulas.

[Calc](Calc.bend) handles a [CSS math](https://www.w3.org/TR/css-values-4/#calc-syntax) subset when the expression fills the declaration. It supports parentheses, nested `calc()`, addition and subtraction in the same unit, multiplication by a number and division by a nonzero number. Binary `+` and `-` require surrounding spaces. Units are px, pt (converted to px), em, rem, %, vh and numbers. Each variable operand supplies a single numeric token. A whole-value variable may also supply a constant formula.

The limits are 192 characters per expression, 32 per numeric token and 10 evaluation levels. Arithmetic uses F32 and rounds to hundredths at the property boundary. Only positioning offsets retain a negative final value. Mixed dimensions such as `100% - 12px`, negative margins, substitutions inside a stored formula, multi-value shorthands containing formulas, `min()`, `max()` and `clamp()` remain open.

## Checks

[CalcCheck](CalcCheck.bend) exercises arithmetic, malformed input and bounds. [CalcPageCheck](CalcPageCheck.bend) checks cascade, cycles, preview and linked CSS, compares every pixel and link rectangle at widths 800, 380, 1,000, 1,001, 560 and 800, then runs [VariableCheck](VariableCheck.bend).

The IANA control used the 0.15.1 helper with literal replacements for the base-size products (28.8, 22.4, 24 and 19.2 px), page width (1,100 px) and navigation width (225 px). Its 5,692-byte result matched the new helper on the original CSS byte for byte. The previous unmodified result was 4,953 bytes. The control and new rendering matched at 800, 299, 300, 380, 560, 750, 751 and back to 800 px, including all 36 link targets and rectangles. Both layouts passed 32 incremental frames against full repaints. Hacker News kept the same 37,160-byte response and identical PNGs at 380, 560 and 800 px. Both sites' initial previews matched the previous release.

These checks isolate the calculations within this engine. The IANA snapshot still has later homepage-specific rules beyond the sheet budget and an unsupported background logo.

## Windowless replay

16 December 2026, Apple silicon, Bend `48afbdd3`, 0.15.1 (`6001c95`) → 0.16.0. [All 208 processes](calc-runs.tsv) ran in alternating order. Times are in ms, memory peaks in MiB. Process figures are medians. Frame percentiles pool the individual steps.

| Local helper | Pairs | Wall | CPU | Peak RSS | Peak footprint | Million instructions |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| IANA preview | 12 | 10 → 10 | 0* → 0* | 4.83 → 4.86 | 2.20 → 2.20 | 69.76 → 69.74 |
| Hacker News preview | 12 | 30 → 30 | 20 → 20 | 7.75 → 7.77 | 5.05 → 5.03 | 341.54 → 341.48 |
| IANA external styles | 16 | 20 → 20 | 20 → 20 | 8.02 → 8.06 | 5.31 → 5.28 | 261.24 → 267.87 |
| Hacker News external styles | 16 | 60 → 60 | 50 → 50 | 6.20 → 6.22 | 3.48 → 3.47 | 742.88 → 743.42 |

Helper measurements include process launch, loopback HTTP and serialization. The OS prints user and system CPU separately in 10 ms increments. `0*` means both components printed as zero at that resolution. IANA style processing used 2.5% more instructions. Equal time medians cannot exclude small differences.

| IANA replay | Pairs | Open | Scroll total | Step p95 | Max | CPU | Peak RSS | Peak footprint |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Default threads | 40 | 16 → 16 | 332 → 329 | 5 → 5 | 36 → 20 | 1,245 → 1,250 | 20.23 → 20.00 | 18.09 → 17.87 |
| One thread | 8 | 37 → 36.5 | 462 → 468 | 5 → 6 | 6 → 8 | 530 → 540 | 11.57 → 11.55 | 9.27 → 9.25 |

The same renderer opened each version's completed response at 800 CSS px and 2×. Open measures decode through first CPU raster with prepared fonts. Scroll covers 128 steps of 14 px. CPU and memory cover the process. No live network, native launch, Metal presentation or input latency is included.

The two default batches gave scroll medians of 345 → 344 and 325 → 327.5. The median **within-pair** difference across both was +8.5 ms per 128 moves (+0.07 ms per move), with a middle half of −16 to +21 ms. Two new steps exceeded 16 ms versus three before. With one thread the new layout took 6 ms more per sequence and used about 2% more instructions. The changed text geometry has a small cost. These results do not establish a speedup. No thread settings changed.

## Reproduce

Use the [fonts and build environment](MEDIA.md#reproduce) and [local captures](SELECTORS.md#reproduce). Keep the old and new helper outputs separate.

```zsh
unset BENDRTS
mkdir -p build/svg build/media
for source in CalcPageCheck VariableBench Fetch; do
  bun --smol ../bend/bend2/main.ts "experiments/web/$source.bend" -o "build/svg/$source"
done
build/svg/CalcPageCheck
build/svg/VariableBench compare literal.reply calculated.reply
```

For each helper time `Fetch preview 800` with the local URL on stdin and `Fetch styles` with the page URL, newline and HTML. For replay put the selected result in `build/svg/prior.reply`. Use `build/svg/VariableBench prior dump` for the pixel check and `/usr/bin/time -l build/svg/VariableBench prior time` for timing. Insert `+RTS --threads 1 -RTS` before `prior` for the diagnostic run.
