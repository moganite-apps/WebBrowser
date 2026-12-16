# Working on the browser

Start with [the vision](vision.txt) §§2, 13 and 15 and the [native UI references](DESIGN.md).

- Bend is the language. Use the experiment title for each window.
- Write the entire browser in Bend, including the engine, native UI, tools and tests. Use `bend guide`. Justify external dependencies.
- Reproduce missing capabilities on upstream Bend. Read `../bend/AGENTS.md` and `../bend/WONTFIX.txt`. Submit a general fix with a regression test in a separate PR to [bendlang/bend](https://github.com/bendlang/bend). Record the PR and tested revision here, then retest after merge. Avoid browser-specific flags and foreign-language workarounds.
- Follow [UniiBot’s native UI](DESIGN.md) for browser controls. Keep page styling independent.
- Prefer [windowless replay](experiments/web/METAL.md#windowless-replay) while the desktop is in use. Reserve visible windows for checks that require them and warn before a run. Each native launch takes keyboard focus.
- Evaluate optimizations on equivalent output and input through the whole frame. Check slow frames, startup, CPU and peak memory alongside the target metric. Keep stalls in the data and report trade-offs before changing defaults.
- Verify and commit each meaningful checkpoint locally. Use the configured author alone, without co-author or AI attribution trailers. Preserve the history when adding a remote.
