# Thread waits during scrolling

**CPU contention contributed to a captured 39 ms stall. Keep the current settings.** On the split-frame build, seven workers used less memory and CPU than eight. Across 64 paired Grid runs, steps over 16 ms fell from six to three, but the worst rose from 31 to 38 ms. The two news controls also took 1 ms longer through their first draw on the repeat. This experiment leaves the 0.12.2 renderer and the eight-worker test build unchanged.

The [four-column follow-up](SCROLL-LANES.md) measures how often the main thread waits for the rest of a batch and compares the cost of splitting the previous image further.

## What stopped the 39 ms movement

[ReleaseProbe](ReleaseProbe.bend) replayed the same 72 links at 2×, moving 14 physical pixels per step for 48 round trips. The macOS Thread State Trace assigned these events to the split-frame run with eight workers. Times are relative to the first return to the CPU after the start marker, rounded to microseconds.

| Event | Time (ms) | State or cause |
| --- | ---: | --- |
| Step 15 starts | ~32 | From the Bend clock |
| Main thread stops running | 35.317 | Blocked |
| Worker 1 leaves its core | 36.501 | Preempted by a different process for 33.740 ms |
| Worker 5 leaves another core | 37.347 | Preempted by another process for 33.152 ms |
| Worker 1 resumes | 70.241 | Running |
| Worker 1 wakes the main thread | 70.459 | Main thread becomes runnable, after 35.142 ms blocked |
| Main thread runs | 70.685 | After 0.226 ms runnable |
| Step 15 ends | ~71 | From the Bend clock |

Instruments reported both workers forced off their cores, and identified worker 1 as the thread that woke the coordinator. The intervals overlap. The strongest evidence is the wakeup chain from worker 1. Worker 5's concurrent preemption alone cannot establish that the coordinator needed its result.

The other three slow movements in the same capture show a different pattern. The coordinator itself spent most of each step preempted. Moving the step boundaries by ±1 ms preserves both findings.

| Step | Elapsed (ms) | Main running | Runnable | Preempted | Blocked | Interrupted |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 15 | 39 | 2.248 | 0.226 | 1.354 | 35.142 | 0.030 |
| 16 | 20 | 2.664 | 0.000 | 17.281 | 0.000 | 0.055 |
| 591 | 24 | 4.969 | 0.654 | 17.235 | 1.010 | 0.132 |
| 1240 | 24 | 4.499 | 0.000 | 19.390 | 0.000 | 0.111 |

The original [59 and 75 ms movements](SCROLL-TAIL.md) and the new ones all came from windowless replays. The earlier logs have no thread timeline. These traces identify a real source of stalls without proving the cause of those two earlier events or measuring presentation latency in Metal.

## Per-thread timing

Instruments recorded the **same time on several threads at once**. Do not add the rows to estimate elapsed time. `Running` is time on a CPU. `Runnable` is ready to run. `Preempted` is off CPU after running. `Blocked` includes waiting for the next batch, so counting all of it as CPU contention overstates the problem. `Interrupted` stays separate. A preemption alone cannot identify the competing work. The Bend pool also calls `sched_yield` before sleeping.

Each capture contains 1,536 steps. The default ten-worker renderer (`base10`) peaked at 12 ms. The split-frame renderer (`col8`) had four steps above 16 ms. Times below are totals per thread in milliseconds. `main` participates in the worker pool. The extra `aux` thread was blocked throughout both measured spans. Worker numbers reflect local trace order. The traces used different instrumentation and system load. Compare the untraced runs for speed.

| Run | Thread | Running | Runnable | Preempted | Blocked | Interrupted |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| base10 | main | 4029.56 | 1.54 | 429.70 | 77.68 | 22.51 |
| base10 | aux | 0.00 | 0.00 | 0.00 | 4561.00 | 0.00 |
| base10 | worker1 | 1465.19 | 91.75 | 601.95 | 2390.07 | 12.03 |
| base10 | worker2 | 1464.92 | 99.44 | 610.95 | 2373.80 | 11.89 |
| base10 | worker3 | 1458.81 | 90.75 | 609.38 | 2390.04 | 12.03 |
| base10 | worker4 | 1460.13 | 94.36 | 615.50 | 2379.16 | 11.87 |
| base10 | worker5 | 1435.88 | 97.15 | 638.42 | 2377.82 | 11.73 |
| base10 | worker6 | 1446.51 | 93.71 | 620.67 | 2388.29 | 11.82 |
| base10 | worker7 | 1454.98 | 96.13 | 615.12 | 2382.89 | 11.88 |
| base10 | worker8 | 1469.08 | 93.51 | 608.03 | 2378.45 | 11.92 |
| base10 | worker9 | 1449.31 | 94.22 | 615.13 | 2390.32 | 12.03 |
| col8 | main | 3084.47 | 7.53 | 1409.17 | 604.63 | 34.20 |
| col8 | aux | 0.00 | 0.00 | 0.00 | 5140.00 | 0.00 |
| col8 | worker1 | 2226.53 | 166.13 | 1554.51 | 1163.41 | 29.41 |
| col8 | worker2 | 2231.74 | 165.15 | 1518.49 | 1194.83 | 29.80 |
| col8 | worker3 | 2221.34 | 170.85 | 1508.19 | 1210.24 | 29.38 |
| col8 | worker4 | 2236.60 | 188.05 | 1482.76 | 1203.36 | 29.23 |
| col8 | worker5 | 2235.29 | 155.00 | 1556.21 | 1163.33 | 30.17 |
| col8 | worker6 | 2182.26 | 168.28 | 1519.67 | 1241.16 | 28.63 |
| col8 | worker7 | 2225.15 | 167.36 | 1504.51 | 1213.70 | 29.27 |

The [per-step ledger](thread-steps.tsv) lists running, runnable, preempted, blocked, interrupted and the longest single runnable or preempted segment clipped to the step, in µs, separated by vertical bars. The first five add up to the width of each step on every thread. The optional phase values are gap, event, runs, guard, index, raster, overlay and seam including release, in ms. Dashes mean absent. Local labels replace OS identifiers. Raw traces can include information about other processes and stay out of the repository.

## Can a smaller worker pool prevent stalls?

The [untraced processes](thread-runs.tsv) used the same split-frame executable from the [previous trial](SCROLL-TAIL.md), changing only Bend's worker count. Run order rotated and reversed. `queueLong` covers all six orders four times. `queueRepeat` starts with seven workers and compares only seven and eight in 40 more pairs.

| Series | Variant | Runs | 512 moves (ms) | CPU (ms) | Peak RSS (MiB) | p50 / p95 / p99 / p99.9 / max (ms) | >16 ms | ≥50 ms |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| queueLong | eight | 24 | 901.5 | 3600 | 20.02 | 2 / 3 / 5 / 10 / 28 | 3 | 0 |
| queueLong | seven | 24 | 852.5 | 3140 | 19.37 | 2 / 3 / 4 / 10 / 38 | 2 | 0 |
| queueLong | six | 24 | 820.5 | 2830 | 18.80 | 2 / 3 / 4 / 14 / 46 | 11 | 0 |
| queueRepeat | seven | 40 | 832.5 | 3140 | 19.43 | 2 / 2 / 3 / 7 / 18 | 1 | 0 |
| queueRepeat | eight | 40 | 830 | 3360 | 20.17 | 2 / 2 / 3 / 6 / 31 | 3 | 0 |
| Pooled | eight | 64 | 834.5 | 3360 | 20.16 | 2 / 3 / 4 / 8 / 31 | 6 | 0 |
| Pooled | seven | 64 | 836.5 | 3140 | 19.41 | 2 / 2 / 4 / 9 / 38 | 3 | 0 |

Over 32,768 steps per configuration, seven workers used less CPU in 61 of 64 pairs and less peak RSS in all 64. The median paired differences for 512 movements were −9 ms elapsed, −260 ms CPU and −0.66 MiB RSS. The medians of the individual series need not have the same difference as the median of paired differences. Seven workers reduced the slow-step count in four pairs and increased it in three. The other 57 tied. The small number of affected runs limits confidence in a reduction.

The six `queuePages` controls used 12 rounds per input. Values read **eight / seven / six**. The two news captures used the text renderer with and without a small logo. Gallery replays cover decoded PNG and JPEG images.

| Fixture | Through first draw (ms) | 128 moves (ms) | CPU (ms) | Peak RSS (MiB) | p99 (ms) | >16 ms | ≥50 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Grid, 72 links | 12 / 12 / 12 | 178.5 / 175.5 / 173.5 | 755 / 700 / 635 | 19.55 / 19.01 / 18.38 | 3 / 3 / 2 | 0 / 0 / 0 | 0 / 0 / 0 |
| News, logo | 22.5 / 23 / 23 | 260.5 / 272 / 254.5 | 1010 / 980 / 870 | 25.48 / 24.41 / 23.70 | 3 / 5 / 4 | 1 / 0 / 0 | 0 / 0 / 0 |
| PNG and JPEG | 16 / 16 / 16 | 210 / 208 / 208.5 | 740 / 680 / 620 | 19.91 / 19.05 / 18.20 | 4 / 3 / 4 | 0 / 0 / 0 | 0 / 0 / 0 |
| Flex, 72 links | 12 / 12 / 12 | 178.5 / 175.5 / 172.5 | 760 / 700 / 640 | 19.66 / 18.90 / 18.30 | 3 / 2 / 2 | 0 / 0 / 0 | 0 / 0 / 0 |
| News, no logo | 23 / 23 / 24 | 267 / 269 / 277.5 | 1050 / 975 / 915 | 25.09 / 24.44 / 23.62 | 4 / 5 / 5 | 0 / 3 / 2 | 0 / 0 / 0 |
| Four repeated pairs | 16 / 16 / 16 | 174.5 / 170.5 / 166 | 560 / 500 / 450 | 19.08 / 18.17 / 17.10 | 3 / 4 / 4 | 0 / 0 / 1 | 0 / 0 / 0 |

The three slow movements for seven workers on the news capture without a logo were 30, 46 and 21 ms, all in round 11. In `queueNews`, 24 additional rounds per news input started with seven workers. Values read **eight / seven**. The three slow steps did not recur together, but the median paired change in time through first draw was +1 ms on both pages. Each configuration had one slow step across the two inputs.

| Fixture | Through first draw (ms) | 128 moves (ms) | CPU (ms) | Peak RSS (MiB) | p99 (ms) | >16 ms | ≥50 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| News, logo | 22 / 23 | 260 / 261 | 1030 / 960 | 25.30 / 24.50 | 3 / 3 | 1 / 0 | 0 / 0 |
| News, no logo | 22 / 23 | 261.5 / 260.5 | 1040 / 960 | 25.09 / 24.44 | 3 / 3 | 0 / 1 | 0 / 0 |

The four timing series contain 464 fresh processes and 117,760 movements without Instruments. Times through first draw use saved inputs. CPU is user plus system time. Totals and peak RSS are process medians. Percentiles use nearest ranks over pooled movements. The 16 ms cutoff counts slow engine steps. Neither network nor Metal presentation is included. [EdgeSuite](EdgeSuite.bend) passed its 14 checks with six and seven workers, including 256 Grid and Flexbox frames checked against full redraws, matching the eight-worker run.

To repeat the untraced comparison, build [ReleaseProbe](ReleaseProbe.bend) and [GridBench](GridBench.bend) in the split copy. Run `ReleaseProbe +RTS --threads 7 -RTS grid long` and repeat with 6 and 8. Time `GridBench` with the same worker arguments, then `grid cards time`, `flex cards time`, `current time`, `prior time`, `gallery scroll` or `dense scroll`. Use `/usr/bin/time -l` and record the order and every movement.

## Reproduction

Use the [pinned toolchain and local inputs](GRID-SCROLL.md#reproduce-offline) and the two source copies described in [the column trial](SCROLL-TAIL.md#reproduction). Build ReleaseProbe as `build/svg/ThreadBase` without the patch and as `build/svg/ThreadCols` with it. Use `grid stages` only on the unpatched renderer. It splits the original renderer into phases. `grid schedule` uses the production draw path, including the split when patched. Compile the accounting tool and its checks in either tree.

```sh
for entry in ThreadLedger ThreadLedgerCheck; do
  bun ../bend/bend2/main.ts "experiments/web/$entry.bend" -o "build/svg/$entry"
done
build/svg/ThreadLedgerCheck
set -eu
d="$PWD/build/scheduler"; mkdir -p "$d"
out="$d/col8"
test ! -e "$out.trace"
xcrun xctrace record --no-prompt --template 'Time Profiler' --instrument 'Thread State Trace' --time-limit 30s --output "$out.trace" --target-stdout "$out.out" --launch -- "$PWD/build/svg/ThreadCols" +RTS --threads 8 -RTS grid schedule
xcrun xctrace export --input "$out.trace" --toc --output "$out.xml"
wc -l "$out.out"
cd build/scheduler
for schema in thread-state;do
 file="col8-$schema.xml"
 xcrun xctrace export --input "col8.trace" --xpath "/trace-toc/run[@number='1']/data/table[@schema='$schema']" --output "$file"
 wc -lc "$file"
done
```

Xcode's command-line Instruments supplies OS scheduling information unavailable from Bend's wall clock. The following conversion uses ripgrep and the system sort and join utilities to resolve Instruments XML references for just the launched process. It assumes the Instruments 16 export schema with one row per line. Use a fresh output name for every capture. Keep scratch space available for multi-gigabyte traces. Publish only the anonymized timing data.

```sh
set -eu
set -o pipefail
export LC_ALL=C
p=col8
f="$p-thread-state.xml"
pid=$(rg -o -r '$1' 'name="ThreadCols" pid="([0-9]+)"' "$p.xml"|head -1)
test -n "$pid"
rg --no-line-number -o -r '$1 $2' "<thread id=\"([0-9]+)\" fmt=\"([^\"]*)\\(ThreadCols, pid: $pid\\)" "$f" > "$p.threads"
cat "$p.threads"
threads=$(cut -d' ' -f1 "$p.threads"|paste -sd '|' -)
rg --no-line-number -o -r '$1 $2' '<thread-state id="([0-9]+)" [^>]*>([A-Za-z]+)<' "$f" > "$p.states"
cat "$p.states"
rg --no-line-number -o -r '$1 $2' '<start-time id="([0-9]+)" [^>]*>([0-9]+)<' "$f" | sort -S 64M -k1,1 >"$p.starts"
rg --no-line-number -o -r '$1 $2' '<duration id="([0-9]+)" [^>]*>([0-9]+)<' "$f" |sort -S 32M -k1,1 >"$p.durations"
rg --no-line-number -o -r '$1 $2 $3 $4' '<row><start-time (?:ref|id)="([0-9]+)"[^<]+(?:</start-time>)?<thread (?:id|ref)="('"$threads"')"(?:/>| [^<]*>.*?</thread>)<thread-state (?:ref|id)="([0-9]+)"[^<]+(?:</thread-state>)?<duration (?:ref|id)="([0-9]+)"' "$f" | sort -S 64M -k1,1 > "$p.refs"
join -o 1.4,1.2,1.3,2.2 "$p.refs" "$p.starts" |sort -S 64M -k1,1 >"$p.times"
join -o 1.2,1.4,1.3,2.2 "$p.times" "$p.durations" |sort -S 64M -k1,1n -k2,2n >"$p.events"
wc -l "$p.refs" "$p.times" "$p.events"
test "$(wc -l < "$p.refs")" = "$(wc -l < "$p.events")"
rg '^(step|phase) ' "$p.out" > "$p.steps"
test "$(wc -l < "$p.steps")" -eq 1536
test "$(wc -c < "$p.steps")" -lt 65536
```

[ThreadLedger](ThreadLedger.bend) reads the four numeric columns in thread and start order (thread reference, start ns, state reference, duration ns). The remaining arguments are the start marker in µs and the five state references in the order running, runnable, preempted, blocked and interrupted. Read those references from the current `.states` file. They vary per capture. Identify the main thread in `.threads`. Use its first running interval after the 89 ms sleep as the start marker, and check elapsed time against the onset of the 151 ms closing sleep. The sample below uses the IDs from this particular capture. To confirm which thread woke another or forced it off a core, inspect the corresponding state transitions in the original Thread State Trace. The four-column export only measures time in each state.

```sh
../svg/ThreadLedger col8.events col8.steps 3210542 7 5426 5524 39 5373 > col8.ledger
```

Bend records integer monotonic milliseconds. The two anchors were 4,562.619 ms apart on `base10` and 5,143.861 ms apart on `col8`, against 4,563 and 5,144 ms on the Bend clock. The step sums of 4,561 and 5,140 ms exclude the final frame check before the second sleep. The ledger clips each interval to each movement, integer-truncates endpoints to µs, preserves zero-length steps and checks the total for every thread and step. The traces contained 4,444,981 and 4,713,405 state intervals for the selected processes. [ThreadLedgerCheck](ThreadLedgerCheck.bend) covers a cross-frame wait, a split input token, timestamps beyond 32-bit nanoseconds and incomplete coverage.
