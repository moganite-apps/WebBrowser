# Apply a theme to the same Atlas links at all three widths.
import Base
import ./MediaBench.bend as M
import ./SelectorBench.bend as A
import ./Browser.bend as B
import ./BrowseCheck.bend as Test
import ./ImageCheck.bend as I
import ../navigation/Layout.bend as L
import ../reader/Flow.bend as F
import ../reader/Paint.bend as R
import ../redraw/Check.bend as Q
import ../../../UniiBots/native/window/Png.bend as PNG

def theme() -> String:
  ":root{--ink:#1b3248;--paper:#e2edf5;--gap:4px;--pad:8px;--cols:repeat(3,1fr)}"
    ++ "@media (width < 720px){:root{--cols:1fr 1fr}}"
    ++ "@media (max-width:30em){:root{--cols:1fr}}"
    ++ "body,a{margin:0}main{display:grid;gap:var(--gap);grid-template-columns:var(--cols)}"
    ++ "a{padding:var(--pad);line-height:var(--leading,20px);background:var(--paper);color:var(--ink)}"

def routes() -> String:
  "<style>" ++ theme() ++ "</style><body><main>" ++ A.links(72n) ++ "</main></body>"

# The static version uses literal values in a separate set of declarations.
def tint() -> String:
  ":root{--sea:#17483f;--foam:#cbede4;--sky:#dae8ff;--gold:#ffe4a1;--clay:#ffd6c7;"
    ++ "--leaf:#e4efb9;--grape:#e9dffc;--pad:16px;--card:var(--foam);--gap:8px}"
    ++ "#guia{background:var(--sea);color:var(--paper,#fff)}.active{color:var(--leaf);font-weight:bold}"
    ++ ".hero{padding:var(--head,18px 24px 16px)}.trip{padding:var(--pad);gap:var(--gap);background:var(--card)}"
    ++ ".sand{--card:var(--gold)}.clay{--card:var(--clay)}.leaf{--card:var(--leaf)}"
    ++ ".sky{--card:var(--sky)}.grape{--card:var(--grape)}.see{color:var(--sea);font-weight:bold}"
    ++ "@media(max-width:480px){:root{--head:12px 14px;--pad:12px;--gap:4px}}"

def literal() -> String:
  "#guia{background:#17483f;color:#fff}.active{color:#e4efb9;font-weight:bold}"
    ++ ".hero{padding:18px 24px 16px}.trip{padding:16px;gap:8px;background:#cbede4}"
    ++ ".sand{background:#ffe4a1}.clay{background:#ffd6c7}.leaf{background:#e4efb9}"
    ++ ".sky{background:#dae8ff}.grape{background:#e9dffc}.see{color:#17483f;font-weight:bold}"
    ++ "@media(max-width:480px){.hero{padding:12px 14px}.trip{padding:12px;gap:4px}}"

def guide(vars: Bool) -> String:
  A.themed(Bool.pick(String,vars,tint(),literal())
    ++ "@media(max-width:480px){body h1{font-size:26px;line-height:34px}body main{padding:0 14px}}")

def dump(+path: String, +w: U32, +state: B.State, +fs: F.Fonts) -> IO(Unit):
  +s = M.reflow(state,fs,w)
  +pw = (w * 2 : U32)
  depth : Nat = 6n+R.depth(pw,1120)
  do IO<Unit>:
    IO.print("width " ++ U32.show(w) ++ " links " ++ U32.show(L.count(I.layout(s))))
    PNG.Png.save("build/media/" ++ path ++ "-" ++ U32.show(w) ++ ".png",
      Test.pixels(M.paint(s,fs,w)),U32.shln(1,depth),pw,1120)

def widths(+path: String, +s: B.State, +fs: F.Fonts) -> IO(Unit):
  do IO<Unit>:
    dump(path,800,s,fs)
    dump(path,560,s,fs)
    dump(path,380,s,fs)

def run(args: List<String>) -> IO(Unit):
  match args:
    case _ <> "atlas" <> +kind <> path <> Nil{}:
      do IO<Unit>:
        +fs : F.Fonts <- F.prepared("build/reader/")
        cfg : B.Config = B.Config{"",fs,800,508,2}
        widths(path,I.open(guide(String.eq(kind,"theme")),cfg),fs)
    case _ <> "saved" <> input <> path <> Nil{}:
      do IO<Unit>:
        +fs : F.Fonts <- F.prepared("build/reader/")
        cfg : B.Config = B.Config{"",fs,800,508,2}
        s : B.State <- M.saved(input,cfg)
        widths(path,s,fs)
    case _ <> "tokens" <> +kind <> mode <> Nil{}:
      do IO<Unit>:
        fs : F.Fonts <- F.prepared("build/reader/")
        M.opening(routes(),String.eq(mode,"dump"),kind,fs)
    case rest: M.run(rest)

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    run(args)
