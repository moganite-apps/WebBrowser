# Does nextDrawable time out?

**The stall is in `nextDrawable`. The evidence argues against its configurable one-second timeout.** All 2,880 recorded calls returned a drawable. A one-second wait also occurred with `allowsNextDrawableTimeout` disabled. Leave the runtime unchanged. There is no demonstrated timeout fix to submit upstream.

## What the slow calls returned

Apple M5, macOS 26.6.2, Bend `origin/main` at `4b23f675`, 15 December 2026. These three calls all used the same 2× image. Each time, the runtime obtained a buffer, encoded the pass, submitted it and waited for completion.

| Run | Native frame | Timeout setting | Acquisition | Metal completion wait | Whole window_show |
| --- | ---: | --- | ---: | ---: | ---: |
| [Unforced](profiles/runtime-natural.txt#L482) | 40 | Default | 1,010.506 ms | 1.573 ms | 1,012.235 ms |
| [Cover on1](profiles/runtime-cover.txt#L157) | 78 | Enabled | 1,014.788 ms | 1.082 ms | 1,015.984 ms |
| [Cover off3](profiles/runtime-cover.txt#L1499) | 24 | Disabled | 1,014.654 ms | 1.676 ms | 1,016.463 ms |

The first call maps to timed frame 16 in the [Bend trace](profiles/runtime-reuse-2x.txt). Its drawing time was 0 ms and `Window.frame` took 1,012 ms. Native logging includes all 24 warm-up frames, so the last row falls just outside the timed benchmark.

In both cover runs above, macOS changed the window's status from visible to covered during the frame. Other transitions completed quickly. The transition alone does not establish the cause.

## Controls and limits

- [Unforced](profiles/runtime-natural.txt) covers four 144-frame runs. The [cover test](profiles/runtime-cover.txt) adds six 144-frame runs. A second [Bend window](Cover.bend) starts 0.65 s after the first process. The order was on, off, off, on, on, off. The setting was read back at the start of each run.
- [Four follow-ups](profiles/runtime-check.txt) and [one longer run](profiles/runtime-steady.txt) checked the setting on the exact layer immediately before and after every acquisition. All 1,440 readings agreed across the call and all command buffers completed. These runs contained no one-second wait, so there is no per-call readback on the slow frame itself.
- In a separate attempt to force starvation, holding drawables did not reliably exhaust the layer. That attempt is excluded. The local SDK describes a possible empty return when the queue times out in `CAMetalLayer.h` lines 95–102 and 147–152. It also allows an unbounded wait with the timeout disabled. No setting was changed in the installed compiler.

The next discriminating measurement is the previous drawable's presentation time alongside the window's visibility transition. The current probe cannot identify which internal compositor operation released the buffer.

## Replay

[RuntimeCheck.bend](RuntimeCheck.bend) checks the saved frame numbers, phase sums, return values, both cover settings and per-call controls offline. Run from the project root with the [same compiler](README.md#reproduce).

```sh
mkdir -p build
bun ../bend/bend2/main.ts experiments/redraw/RuntimeCheck.bend -o build/runtime-check
build/runtime-check
```

A `probe` row records the frame, nil flag, total time and six consecutive spans in microseconds. The spans cover setup through worker dispatch, drawable acquisition, encoding through commit, completion wait, main queue notification and loop return. Each span is truncated independently. A `state` row records the frame, visibility before and after, then app activity before and after. A `check` row records the frame, timeout before and after, then command completion.

The app, second window and replay are Bend. Native timestamps came from temporary diagnostic builds of `bend2/effs/window.c`, the Objective-C/Metal backend. The probes are separate from the browser and upstream runtime.
