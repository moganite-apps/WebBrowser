# Scrolling pages with images

The previous [scroll path](SUBTILE.md) repainted the entire body whenever a document had an image slot, even one far outside the viewport. Wheel events also woke the gallery to check which images had entered the viewport. [The event loop](main.bend) treated that pending scan like a possible page replacement.

## Reuse the visible image

- Keep polling the gallery. A scan with no visual change can reuse the previous frame. [Scroll](Scroll.bend) checks the gallery revision, which changes when a decoded bitmap enters the cache. If a result arrives on the same wheel event, the new frame paints the whole body with the current images. Pruning during a scan keeps every visible key.
- Round the reusable band inward to the 128 px cells actually shared by the renderer. It contains the previous composite, including any visible parts of the images. [PhotoPaint](PhotoPaint.bend) selects slots intersecting each exposed strip in document coordinates. It clips in physical pixels and preserves the original source coordinates, including for repeated images and partial rows.
- When the page cache is populated, share a subtree when the source square aligns. Otherwise join adjacent source rows locally. For boundary squares of 512 px or less, visit the four children in sequence to limit scheduling overhead. The larger regions and the painting of exposed cells can still run in parallel. Keep only the toolbar for the final seam. Empty caches use the existing text renderer, including its original scheduling and alignment rules.
- Keep the existing cache limits, sampling and decoder. There is no second retained viewport. A failed overlap check restores the full overlay. The 1×, resize, navigation, pending CSS, mixed input, changed toolbar and large jump paths keep their existing redraw behaviour.


## Results for 0.10.5

Each arrow compares a full body repaint with reuse in the same executable (`qfinal`). The compilers were idle. Each row covers 1,024 moves per mode.

| Page and displacement | Pairs | Scroll p50 / p95 / p99 / max (ms) | >16 ms | Total scroll (ms) | CPU (ms) | Peak RSS (MiB) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Gallery, 14 px | 8 | 5 / 7 / 8 / 26 → 3 / 5 / 6 / 7 | 4 → 0 | 669 → 430 | 2440 → 1985 | 23.30 → 22.63 |
| Repeated, 14 px | 8 | 4 / 6 / 7 / 7 → 3 / 4 / 5 / 5 | 0 → 0 | 570.5 → 371 | 1950 → 1565 | 22.06 → 21.82 |
| Repeated, 16 px | 8 | 3 / 4 / 5 / 5 → 1 / 2 / 3 / 3 | 0 → 0 | 393.5 → 176 | 1690 → 1100 | 21.16 → 19.90 |
| Repeated, 128 px | 8 | 4 / 8 / 9 / 10 → 2 / 5 / 5 / 6 | 0 → 0 | 604 → 302.5 | 2220 → 1550 | 25.41 → 21.73 |

All 32 pairs reduced elapsed movement time and CPU. Peak RSS fell in 31 pairs. At 14 px, the median time for 128 moves fell by 36% on the gallery and 35% on the repeated page. CPU fell by 19% and 20%. The slowest of the 4,096 optimized moves took 7 ms. Median load plus first paint was 33 ms in both modes on all four inputs. First paint alone took 5 ms on the gallery and 4 ms on the other inputs.

A diagnostic series (`qfinalref`, four pairs per page) also drew and compared an independent final frame. All comparisons passed. With this extra work, peak RSS at 14 px changed from 24.00 to 23.92 MiB on the gallery and from 22.59 to 23.09 MiB on the repeated page. Keeping that check separate measures memory in the normal draw path. The results apply to cached images at these sizes and do not predict stalls during downloads, decoding or presentation.

### Text control

The same text benchmark links the previous and new renderers in separate builds (`qisolated`). Both use scroll reuse.

| Page and displacement | Pairs | Scroll p50 / p95 / p99 / max (ms) | >16 ms | Total scroll (ms) | CPU (ms) | Peak RSS (MiB) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Paragraphs, 14 px | 8 | 3 / 4 / 5 / 6 → 3 / 4 / 5 / 6 | 0 → 0 | 411 → 410.5 | 1900 → 1905 | 22.08 → 21.86 |
| Paragraphs, 16 px | 8 | 4 / 5 / 6 / 6 → 4 / 5 / 6 / 6 | 0 → 0 | 514 → 513 | 3090 → 3090 | 22.34 → 22.24 |
| Paragraphs, 128 px | 8 | 4 / 5 / 5 / 6 → 4 / 5 / 5 / 14 | 0 → 0 | 474 → 473 | 2145 → 2140 | 23.27 → 23.18 |

The 14, 16 and 128 px medians stayed at 3, 4 and 4 ms. The largest change in median CPU was 5 ms per process and median peak RSS stayed within 0.22 MiB. One 128 px move reached 14 ms, up from a maximum of 6 ms. All 3,072 moves on the new renderer stayed under 16 ms.

## Method

[PhotoScrollBench](PhotoScrollBench.bend) uses two saved images at 112 × 112 and 240 × 178 points. `gallery` places the pair above paragraphs. `dense`, `aligned` and `long` repeat the pair four times. Each process loads the same saved tiles, checks that every slot is cached, draws the first frame and scrolls 128 times at 800 × 560 points, 2×. The direction reverses every 16 moves. Pending visibility scans run as they do in the event loop.

The [raw data](photo-scroll-runs.tsv) preserve process order within each series. The starting build alternates each round. Times are milliseconds. Movement quantiles pool all steps per input and mode, using nearest rank for p95 and p99. Totals, CPU across workers and peak RSS are medians across processes. The process clock has 10 ms resolution and the movement clock has 1 ms resolution. CPU and memory include setup and shutdown. All stalls are included.

All runs were windowless. The load and first paint clocks start after font preparation and include reading and unpacking local tiles. They exclude network, image decoding, app launch and Metal presentation.


## Pixel checks

[PhotoScrollCheck](PhotoScrollCheck.bend) compares the whole visible frame with a fresh independent draw after each move. In the synthetic suite a bitmap arrives as the page scrolls, followed by tests with empty slots, a high-contrast pattern, repeated images, a 1× fallback, odd viewport dimensions and jumps. The captured suite uses PNG and JPEG tiles and includes round trips at 14, 16 and 128 px plus mixed fractional, short and long steps. The suites compare 119 and 114 frames respectively. [ScrollCheck](ScrollCheck.bend) covers 197 additional text and table moves.

## Reproduction

Use the [pinned compiler and fonts](BROWSING.md#reproduce) from the project root. The synthetic test needs no network or image capture. For the captured test and timing runs, use the two previously saved [gallery tiles](FRAMES.md#checks-and-reproduction) in `build/web`. Both SHA-256 hashes matched those in the earlier measurements.

```sh
export BEND_LIB="$PWD/build/hub"
mkdir -p build/photo-scroll
for name in PhotoScrollCheck PhotoScrollBench ScrollCheck; do
  bun ../bend/bend2/main.ts "experiments/web/$name.bend" -o "build/photo-scroll/$name"
done
build/photo-scroll/PhotoScrollCheck
build/photo-scroll/PhotoScrollCheck captured
build/photo-scroll/ScrollCheck
for kind in gallery dense aligned long; do
  /usr/bin/time -l build/photo-scroll/PhotoScrollBench "$kind" base
  /usr/bin/time -l build/photo-scroll/PhotoScrollBench "$kind" scroll
done
```


## Earlier experiments

The first candidate (`New`) copied the shared band and restored the two exposed strips. In `qsame` it reduced the median 14 px gallery movement from 7 to 4 ms. Median peak RSS rose from 23.34 to 24.53 MiB. A single-worker control (`qone`) still showed an increase of 0.50 MiB and a four-worker control (`qfour`) showed 0.38 MiB. Both used the stock runtime thread option only for measurement.

`Trim` removed the interiors of decoded photos before shifting the rest of the frame and painted all visible images again from the cache. `Share` kept original leaf references when combining squares. Both improved total 14 px gallery time but still increased median peak RSS by 0.67 and 0.86 MiB respectively. The 16 px CPU increase was particularly visible in `qshare`. These are paired comparisons against the previous renderer within each series under varying system loads.


The shared implementation (`Compact`, `CompactCheck`) improved the 14 px gallery median from 7 to 5 ms in `qconfirm`. Under load, including simultaneous compilation (`qworking`), the repeated gallery still had a 122 ms step. Across both series the count above 16 ms fell from 715 to 243 out of 8,192 moves per mode. Peaks can recur under load.

The text control ruled out shipping that version unchanged. At 14 and 16 px the median peak RSS rose by 1.02 and 1.48 MiB in `qmatched`. The final version keeps the original text traversal and band structure. Only a populated gallery uses the new traversal and cropped overlay.

## Reading the runs

- `qfinal` and `qfinalref` use `FinalCheck`, a single executable linking the gallery and text tests and benchmarks. `base` and `scroll` time full body paint and reuse respectively. Both sample the last frame and check the final position and gallery revision. `full` and `reuse` also rasterize a second frame for comparison, which contributes to the process peak. The app does not create that extra frame.
- `qisolated` compares [0.10.4](https://github.com/moganite-apps/WebBrowser/commit/5d18c91) (`TextOld`) with the final renderer (`TextFinal`) using the same [standalone text driver](https://github.com/moganite-apps/WebBrowser/blob/a6cb8d7/experiments/web/ScrollBench.bend). `unaligned`, `small` and `large` are 14, 16 and 128 px. `qmatched` uses that driver with the shared-path prototype (`TextNew`). `qtext` uses combined test executables.
- `qtrial`, `qtrim`, `qshare` and `qcompact` compare 0.10.4 (`Old`) against successive prototypes with a final pixel check. `qsame`, `qone` and `qfour` compare the two modes of the first candidate. `qworking` and `qconfirm` compare `base` with `scroll` on the last shared-path prototype. `qref` includes the additional pixel check on the same build. A dash marks a missing counter.
