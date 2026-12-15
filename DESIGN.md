# Native UI

Use `UniiBots/native/window/` at `09255d0` as the reference for browser controls. Pages keep their own styles.

![Light and dark tab examples with resting, hovered and selected rows](design/sidebar.png)

[Sample tabs rendered in Bend](design/sidebar.bend) · Regenerate from `design/` with `bend sidebar.bend` and a sibling UniiBots checkout.

| Role in `Tokens.bend` | Light | Dark |
| --- | --- | --- |
| Window · `K.bg0 → K.bg1` | `#B8B8B8 → #A8A8A8` | `#242424 → #181818` |
| Panel · `K.pane / K.ink` | `#FFFFFF / #181818` | `#202020 / #E8E8E8` |
| Sidebar · `K.sub / K.dim / K.text` | Black 48 / 64 / 80% | White 48 / 64 / 80% |
| Hover · `K.hot` | Black 8% | White 8% |
| Selected · `K.sel` | White 80% + shadow | White 24% + shadow |

- **Geometry** · In `Estilo.bend`, the 256 pt sidebar has 8 pt padding. Search is 36 pt high. Two-line rows occupy 44 pt plus 2 pt above and below. Use 16 pt icons in 32 pt buttons. Corners are 6 pt on panels and buttons, 10 pt on rows and fields.
- **Type** · Inter 14 Medium for row titles, 11 Regular for subtitles, 14 Regular for search.
- **States** · In `App.bend`, `Row.bg` is transparent at rest. Selection takes precedence over hover. Use a smooth gradient without grain.
- **Motion** · `Motion.bend` slides into compact mode in 120 ms. The floating sidebar enters in 240 ms and exits in 160 ms after a 160 ms delay, without overshoot.

Name values by role in Bend. Check both themes, contrast, keyboard focus and reduced motion. Use stronger text than the sample subtitles for site origins and permissions.
