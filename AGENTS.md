# Working on Bend Browser

Read [the vision](vision.txt), especially §§2, 13 and 15. Start with the smallest reproducible experiment that answers the current question.

- Write the whole browser in Bend, including the engine, native UI, tools and tests. Use `bend guide` and check the actual compiler revision. Justify external dependencies.
- If Bend lacks a capability, reduce it to a test against upstream. Check `../bend/AGENTS.md` and `WONTFIX.txt`. Implement the general fix on a separate branch and open a PR against [bendlang/bend](https://github.com/bendlang/bend). Record the PR, tested revision and result here. Retest on upstream after merge. Avoid browser-only flags and foreign-language workarounds.
- Use UniiBot’s native window as the UI reference. Keep website rendering independent of the browser theme.
- Verify each meaningful change and commit it as a small local checkpoint. Use the configured Git author alone. Never add co-author or AI attribution trailers. Keep the history intact when connecting a remote.
