# At 800 px both modes put 72 live links into the same three columns.
# This driver also runs on the previous revision for a paired comparison.
import Base
import ./Browser.bend as B
import ./ImageCheck.bend as I
import ./BrowseCheck.bend as Test
import ./StyleBench.bend as Bench
import ./SvgPageCheck.bend as Page
import ./SvgReplay.bend as Replay
import ./View.bend as V
import ../navigation/Layout.bend as L
import ../reader/Flow.bend as F
import ../redraw/Check.bend as Q
import ../redraw/Timing.bend as M
import ../../../UniiBots/native/window/Png.bend as PNG

def links(n: Nat) -> String:
  match n:
    case 0n: ""
    case 1n++k:
      +id = U32.show((72 - U32.from_nat(k) : U32))
      "<a href='/map/" ++ id ++ "'>Roteiro " ++ id ++ " do Atlas</a>" ++ links(k)

def page(mode: String) -> String:
  layout = Bool.pick(String,String.eq(mode,"grid"),
    "display:grid;grid-template-columns:repeat(auto-fit,minmax(248px,1fr))","display:flex;flex-wrap:wrap")
  "<style>body,a{margin:0}main{" ++ layout ++ ";gap:4px}a{flex:0 0 248px;padding:8px;"
    ++ "line-height:20px;background:#e2edf5;color:#1b3248}</style><body><main>" ++ links(72n) ++ "</main></body>"

def finish(dump: Bool, name: String, +s: B.State, cfg: B.Config, fs: F.Fonts, frame: V.Frame, now: Nat) -> IO(Unit):
  match dump:
    case False{}: Page.walk(128n,s,cfg,fs,frame,0,now)
    case True{}:
      do IO<Unit>:
        Q.assert(U32.is_eq(L.count(I.layout(s)),72),"missing links in benchmark")
        PNG.Png.save("build/svg/" ++ name ++ "-bench.png",Test.pixels(frame),2048,1600,1120)

def measure(+mode: String, dump: Bool, +fs: F.Fonts) -> IO(Unit):
  +cfg : B.Config = B.Config{"",fs,800,508,2}
  do IO<Unit>:
    html : String <- IO.pure(String,page(mode))
    +start : Nat <- IO.now()
    +s : B.State <- IO.pure(B.State,I.open(html,cfg))
    +ready : Nat <- IO.now()
    frame : V.Frame <- I.measured(Bench.draw(s,fs,[]))
    shown : Nat <- IO.now()
    IO.print("load " ++ U32.show(M.elapsed(ready,start)) ++ " paint " ++ U32.show(M.elapsed(shown,ready)))
    now : Nat <- IO.now()
    finish(dump,mode,s,cfg,fs,frame,now)

def run(args: List<String>) -> IO(Unit):
  match args:
    case _ <> name <> "cards" <> kind <> Nil{}:
      do IO<Unit>:
        fs : F.Fonts <- F.prepared("build/reader/")
        measure(name,String.eq(kind,"dump"),fs)
    case other: Replay.run(other)

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    run(args)
