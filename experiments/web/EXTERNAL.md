# Linked CSS on macOS

Open `www.iana.org`. Scroll or follow **Learn more.** while the page is still loading its styles. Back restores the last committed document, scroll position and link focus. A page left before its styles arrive can return as the initial text. Reload to request the styles again.

## Loading and interaction

1. [The reader](StyledHtml.bend) collects embedded and linked sheets in DOM order. The first view uses the existing reader or the page's [embedded CSS](CSS.md). If there is work to do, the private preview response also contains the HTML snapshot after an ASCII record separator. Text and URL fields exclude that control. Only the first separator is significant.
2. [The window](Browser.bend) starts another Bend worker with the validated final address and snapshot over stdin. It does not refetch HTML, write it to disk or retain it in history. The response task is attached to that particular page, including during edits and resizing. Leaving or reloading closes its channel. A detached process may still run until its deadline.
3. [The worker](FetchSheets.bend) resolves URLs against the first base and the final page location. It fetches each of the first three distinct eligible URLs once, in order. A repeated link participates again at its original position. Failed sheets contribute no rules. The [cascade](Sheets.bend) sorts the combined rules once and preserves inline priority.
4. A completed update waits for reading mode, no held target and five polls after a scroll change. The window lays out once at its current size, replaces the cached document and invalidates the previous frame and visible glyphs. [Reflow](Reflow.bend) tries to keep the first visible line by a short text prefix and restores keyboard focus by destination. If wrapping or hidden text defeats the match, the prior offset is clamped to the new range.

## Limits

- Only HTTP(S) on the document's scheme, host and port, including up to two redirects per sheet. No third-party hosts, credentials, referrer, imports, nested resource loads or execution. A link must include the stylesheet token. Alternate, disabled and integrity-protected links are skipped. The type must be empty or text/css. Unqualified, screen, all and supported [width conditions](MEDIA.md) qualify. A successful response needs HTTP 200 and a text/css media type.
- The optional pass handles HTML up to 128 KiB. Each sheet is checked after transfer against 128 KiB. Like the document limit, this does not bound the HTTP client's peak allocation. Per-attempt timeout is 2 s. The entire second worker has 6.5 s, including decoding. If it times out, the first view stays usable.
- Parse up to 32,768 characters per linked sheet. The first 128 block endings use the full parser. The next 192 only admit rules mentioning backgrounds, display or flex direction, including relevant media conditions. Embedded sheets share 32,768 characters. Keep up to 192 selectors across sources. A group with more than eight selectors is skipped as a unit, so a long reset cannot accidentally affect only the first few types. A long reset can outrun the subset of later rules that this text renderer understands. [CSS variables](VARIABLES.md) can cross stylesheet boundaries. [Background images](BACKGROUNDS.md) use the final stylesheet URL after redirects. Container queries remain open. See [images](IMAGES.md) for HTML image support. The visible page may change once as the CSS arrives.

## Reproduce

Use the [pinned macOS build](BROWSING.md#reproduce), including both the window and `Rede`. Run from the repository root. Only the last command needs the network.

```sh
for name in ExternalCheck StyleBench; do
  bun ../bend/bend2/main.ts "experiments/web/$name.bend" -o "build/web/$name"
  "build/web/$name" +RTS --gpu-build -RTS
done
build/web/ExternalCheck +RTS --gpu off -RTS
build/web/ExternalCheck +RTS --gpu on -RTS
/usr/bin/time -l build/web/StyleBench +RTS --gpu on -RTS linked
/usr/bin/time -l build/web/StyleBench +RTS --gpu on -RTS plain
build/web/ExternalCheck +RTS --gpu on -RTS live
```

[ExternalCheck](ExternalCheck.bend) injects a 450 ms delay into the style result. It checks input while waiting, stale results, failed sheets and pixel equality with embedded CSS. The live run saves both IANA views under `build/web` before exercising the first link, Back and Forward. The link order and styles can change on the public site.

## Measurement on this Mac

Compare with revision `0137cda` using the same fonts, 800 × 560 points at 2× and Metal. Use `styled` on the old binary and `linked` on the new one. The 48 paragraphs, declarations and expected pixels are identical. The other fixture has no sheet. Each process measures loading through the first raster, sixteen scroll steps of 64 points with glyph reuse, and Back. This isolates parsing and drawing from HTTP, worker startup and presentation. It does not measure time until a remote sheet arrives. [Raw runs](external-runs.tsv) keep all stalls.

The first eight alternating pairs gave a 16 ms median for styled scroll on both builds. The nearest-rank 95th percentile rose from 26 to 49 ms. Plain scroll also spiked. Reversing the starting order for twelve more pairs gave 13 ms on both builds and respective p95 values of 19 and 18 ms. The first two series used the parser before the inline declaration and long selector group fixes. The fixture uses neither of those cases. The difference in slow frames is sensitive to run conditions.

Twelve alternating pairs of signed app launches from outside the checkout used `Navegador +RTS --gpu on -RTS smoke`. This interval includes four native frames, presentation and close, with no website open. Median lifetime went from 410 to 390 ms, median CPU time from 345 to 335 ms and median peak RSS from 100.8 to 103.0 MiB. The first pair took 1.43 and 2.18 seconds. Those outliers remain unexplained and precede any CSS request. The cold-start cost needs more investigation.

### Final parser

The `checked` series uses a fresh build after the parser fixes, one warm-up per binary and 16 alternating pairs per fixture. All time figures are medians in milliseconds unless labeled otherwise. Each scroll column covers 256 steps. CPU is user plus system for the whole benchmark process. Peak RSS is in MiB.

| Metric | Embedded 0.2 | Linked 0.3 | Plain 0.2 | Plain 0.3 |
| --- | ---: | ---: | ---: | ---: |
| Load through first raster | 26 | 26.5 | 25 | 24 |
| Scroll | 14 | 14 | 14 | 14 |
| Scroll p95 | 21 | 20 | 19 | 22 |
| Slowest scroll | 28 | 36 | 34 | 33 |
| Back | 29 | 31 | 31 | 29 |
| CPU | 980 | 1005 | 990 | 985 |
| Peak RSS | 61.0 | 62.6 | 61.0 | 61.9 |

The linked fixture and embedded fixture matched pixel for pixel at 1600 × 1120. The initial IANA raster and the earlier embedded sample also matched their prior PNGs. Scroll medians held, with a higher worst linked frame, higher plain p95 and slightly more memory. These samples cannot rule out slow-frame regressions.

In the final Metal interaction check, the preview drew in 18 ms and four scroll steps finished by 76 ms with a 450 ms delay injected into the reply. This clock starts after the test has built the initial document. The real HTTPS test measured from address entry through drawing. IANA appeared at 266 ms and restyled at 480 ms in the last run. Another run took 1,139 and 1,423 ms respectively. Neither includes the compositor. Both exercised the link, Back and Forward. Timing is site and network dependent.
