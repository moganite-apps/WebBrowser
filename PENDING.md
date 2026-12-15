# Open performance issues

## 01 · Intermittent macOS frame stall

**Open · Continue experiments and retain every stall in results.** A [2× fixed image](experiments/redraw/RUNTIME.md) waited about one second in `nextDrawable` three times in 2,880 calls. All returned valid drawables. [Another 16,344 calls](experiments/redraw/OCCLUSION.md) included 83 transitions to full coverage without a repeat. Cause unknown.

On recurrence, save the input, scale, frame number and phase timings. Reproduce with the native probes and a simultaneous Metal System Trace before attributing the wait to Bend or macOS. A fix needs a reproducer and a passing regression test. A faster average alone cannot close this issue.

## 02 · First pixel pass after a pause

[Paired launches](experiments/navigation/OPENING.md) showed an extra 248 ms on average in the first pixel pass with Metal enabled after a pause. Both modes still used the original cell builder at that point. Trace GPU setup, dispatch and completion separately. Include the first interaction so any work deferred past opening stays visible.
