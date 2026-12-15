# Open performance issues

## 01 · Intermittent macOS frame stall

**Open · Continue experiments and retain every stall in results.** A [2× fixed image](experiments/redraw/RUNTIME.md) waited about one second in `nextDrawable` three times in 2,880 calls. All returned valid drawables. [Another 16,344 calls](experiments/redraw/OCCLUSION.md) included 83 transitions to full coverage without a repeat. Cause unknown.

On 15 December 2026, [pair 5, immediate launch](experiments/navigation/profiles/metal-window.txt#L55-L60) at 2× with default Metal spent 1,050 ms in `Window.frame` on action 36, Tab on the market page. Setup, drawing and event checks took 0, 24 and 2 ms. This run had no trace inside the presentation call. Its cause is still unknown.

Reproduce with the native probes and a simultaneous Metal System Trace before attributing the wait to Bend or macOS. A fix needs a reproducer and a passing regression test. A faster average alone cannot close this issue.

## 02 · First pixel pass after a pause

[The first compute call](experiments/navigation/METAL.md) reproduced the delay without a window. Its cost scaled with the shared buffer size. A 512 MiB span saved 104 ms on average through first focus, with less room for page data. Keep it opt-in. Check larger pages and long sessions, and trace driver submission and GPU execution across the [post-pause spikes](experiments/navigation/OPENING.md).
