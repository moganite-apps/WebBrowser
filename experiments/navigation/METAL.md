# First Metal dispatch on macOS

**The first compute call waits longer with a larger shared buffer.** Reducing the span to 512 MiB saved 104 ms on average from process launch through first focus in this workload. Leave the default unchanged. The smaller span also limits how much the browser can allocate.

## Where the time goes

[MetalProbe](MetalProbe.bend) prepares the same 1600 × 1120 index and cells before any dispatch. One process paints a solid colour, the index and the index again. Its partner swaps the first two calls. Both use the same `Frame.node!` entry. Neither opens a window. Each checks all visible pixels after the last clock.

In the [workload swap](profiles/metal-probe.txt), a solid colour took 156.5 ms on average when first and 0.5 ms when second. The index took 118.5 ms when first and 5 ms when second. The wait follows the first call even without glyphs, a drawable or a compositor in that call. With CPU rasterization the first call took 0–2 ms. A synchronous warm-up would put that wait earlier in startup.

The [size test](profiles/metal-size.txt) changed only the runtime option in 32 consecutive fresh processes. Each size occupied each launch position twice. All times below are host means in ms, eight processes per setting.

| GPU option | Prepare scene | First solid colour | Index | Repeat index |
| --- | ---: | ---: | ---: | ---: |
| `512MB` | 18.00 | 25.13 | 5.88 | 5.75 |
| `1GB` | 18.50 | 47.50 | 7.13 | 6.25 |
| `2GB` | 18.13 | 93.00 | 6.63 | 6.00 |
| `on` | 18.00 | 91.38 | 7.38 | 6.50 |

Bend [sets up the shared buffer and pipeline](https://github.com/bendlang/bend/blob/4b23f675ed351e51e7ef3d532f0e48a5fbdd387c/bend2/comp.ts#L4915-L4948) before the first Bend action. The default span is device-dependent and capped at 2 GiB. The [compute loop](https://github.com/bendlang/bend/blob/4b23f675ed351e51e7ef3d532f0e48a5fbdd387c/bend2/comp.ts#L4964-L4989) commits work and waits for completion.

In a separate [process sample](profiles/metal-stacks.txt), the main thread appeared in `waitUntilCompleted` 162 times. The submission thread appeared in `IOGPUCommandQueueSubmitCommandBuffers` under the Metal queue 159 times. With 512 MiB those counts were 13 and 1. These stacks cover all three calls, overlap across threads and cannot be added or treated as GPU execution times. The delay is consistent with first-use work during submission. The driver operation and the reason for larger spikes after pauses remain unresolved.

## Does the gain reach the user?

[Eight pairs of windows](profiles/metal-window.txt) ran the same [Opening](Opening.bend) executable in `bins` mode. Each pair starts after a 12 s pause, then launches its partner immediately. Order is balanced. Both modes use the original builder for opening, then the single-pass builder. The opening clock starts at font loading and stops after the first submission and event checks. Physical display latency is outside these measurements.

| [Native window results](profiles/metal-summary.txt#L85) | Default Metal | 512 MiB |
| --- | ---: | ---: |
| First pixels, mean ms | 154.63 | 30.50 |
| First presentation call, mean ms | 119.88 | 94.13 |
| Opening, median / max ms | 353.5 / 829 | 250.5 / 282 |
| Opening after pause / immediate, mean ms | 479 / 348.75 | 250.5 / 246.25 |
| First focus alone, mean ms | 9.63 | 10.50 |
| Next 352 frames, p95 / max ms | 23 / 1076 | 22 / 35 |
| Scroll / Back / Forward, p95 ms | 17 / 24 / 24 | 17 / 23 / 27 |
| Process CPU, mean s | 3.00 | 2.90 |
| Maximum RSS, MiB | 121.06 | 121.20 |

The [1,076 ms frame](profiles/metal-window.txt#L57) included 1,050 ms in `Window.frame` during Tab on the market page. It stays in the results. The experiment cannot attribute this [separate stall](../../PENDING.md) to buffer size. First focus and Forward p95 increased slightly.

[MetalStart](MetalStart.bend) repeated four pairs with a parent clock just before `Process.run`. The child reads the same macOS monotonic clock immediately before starting the opening test. [These independent launches](profiles/metal-start.txt) include process creation, runtime initialization and argument handling. The means through focus include the same scripted two Tabs.

| Mean ms from launch | Default Metal | 512 MiB |
| --- | ---: | ---: |
| Before font loading | 53.75 | 57.75 |
| Through first submission | 407.50 | 304.00 |
| Through first focus | 416.75 | 312.50 |

## Why the smaller span remains optional

RSS measures resident memory. The [runtime layout](https://github.com/bendlang/bend/blob/4b23f675ed351e51e7ef3d532f0e48a5fbdd387c/bend2/comp.ts#L3358-L3393) reserves 392.25 MiB of address space for allocator slots, rings and stacks alone. A 512 MiB span leaves under 120 MiB before static data and page overhead. [Growth is disabled with GPU compute](https://github.com/bendlang/bend/blob/4b23f675ed351e51e7ef3d532f0e48a5fbdd387c/bend2/comp.ts#L5253-L5297). A 256 MiB trial failed at setup. Larger documents and long sessions need capacity tests before changing the default.

[DrawCheck](DrawCheck.bend) passed five openings, 110 navigation frames and four boundary cases at each setting, with zero differing pixels between renderers. The three [PaintCheck](PaintCheck.bend) PNGs were byte-identical across settings. To try the smaller span after the [navigation build](NAVIGATION.md#reproduce), run these commands.

```sh
build/navigation/main +RTS --gpu-build -RTS
build/navigation/main +RTS --gpu 512MB -RTS
```

## Reproduce

Apple M5, macOS 26.6.2, 24 GiB, ten workers, 800 × 560 pt at 2×. Use the pinned navigation setup and prepared fonts. Run from the project root. The probe was rebuilt after the workload swap to add an attachment delay in `trace` mode only. Each comparison used a single executable and a prebuilt GPU archive.

```sh
for name in MetalProbe Opening MetalStart MetalReview; do
  bun ../bend/bend2/main.ts "experiments/navigation/$name.bend" -o "build/navigation/$name"
done
for name in MetalProbe Opening MetalStart; do
  build/navigation/"$name" +RTS --gpu-build -RTS
done
build/navigation/MetalReview > build/navigation/metal-summary.txt
cmp build/navigation/metal-summary.txt experiments/navigation/profiles/metal-summary.txt

build/navigation/MetalProbe +RTS --gpu on -RTS flat
build/navigation/MetalProbe +RTS --gpu 512MB -RTS index
/usr/bin/time -l build/navigation/Opening +RTS --gpu 512MB -RTS bins
build/navigation/MetalStart +RTS --gpu off -RTS 512MB
build/navigation/MetalProbe +RTS --gpu on -RTS trace &
pid=$!
sample "$pid" 3 1 -file build/navigation/metal.sample
wait "$pid"
```

Use the chronological order in the raw files to repeat each series. Probe fields are workload, workers, preparation and three call times. Prefix them with the GPU option and, for paired runs, pair number and slot. Window records use the [opening format](OPENING.md#reproduce) with the GPU option after the slot. MetalStart prints the child's GPU setting, the three opening lines and the pre-font interval. [Replay](MetalReview.bend) checks order, counts, timing sums and the recorded frame sequences. The stack excerpt is an independent diagnostic.
