# One stop per process so later frames cannot affect an earlier peak.
# Run the production scroll path for timings. Instrumented phases and
# independent full renders are separate modes.
import Base
import ./GridBench.bend as Cards
import ./IconTrace.bend as Trace
import ./SvgPageCheck.bend as Page
import ./StyleBench.bend as Bench
import ./Browser.bend as B
import ./Content.bend as C
import ./ImageCheck.bend as I
import ./BrowseCheck.bend as Test
import ./StyledHtml.bend as Html
import ./View.bend as V
import ./ScrollCheck.bend as Check
import ../navigation/Layout.bend as L
import ../navigation/History.bend as H
import ../navigation/Pages.bend as D
import ../reader/Flow.bend as F
import ../redraw/Check.bend as Q
import ../redraw/Timing.bend as M
import bend-kit-url@0.4.1.0/url.bend as U

def turns(n: Nat) -> List<&2,F32>:
  match n:
    case 0n: []
    case 1n+k: Check.path(16n,(0.0 - 14.0 : F32),Check.path(16n,14.0,turns(k)))

def finish(mode: String, s: B.State, cfg: B.Config, fs: F.Fonts, frame: V.Frame, now: Nat) -> IO(Unit):
  match mode:
    case "first": IO.print("painted")
    case "once": Page.walk(32n,s,cfg,fs,frame,0,now)
    case "three": Page.walk(96n,s,cfg,fs,frame,0,now)
    case "four": Page.walk(128n,s,cfg,fs,frame,0,now)
    case "trace": Trace.steps(128n,s,cfg,fs,frame,0,now,False{})
    case "check": Check.cycle(turns(4n),s,frame,cfg,fs,1600,1120,2)
    case _: IO.die(Unit,1,"unknown stop")

def draw(mode: String, +s: B.State, cfg: B.Config, +fs: F.Fonts, start: Nat) -> IO(Unit):
  match mode:
    case "layout": Q.assert(U32.is_eq(L.count(I.layout(s)),72),"expected 72 links")
    case next:
      do IO<Unit>:
        +laid : Nat <- IO.now()
        frame : V.Frame <- I.measured(Bench.draw(s,fs,[]))
        shown : Nat <- IO.now()
        IO.print("load " ++ U32.show(M.elapsed(laid,start)) ++ " paint " ++ U32.show(M.elapsed(shown,laid)))
        now : Nat <- IO.now()
        finish(next,s,cfg,fs,frame,now)

def layout(mode: String, reply: C.Reply, +cfg: B.Config, fs: F.Fonts, start: Nat) -> IO(Unit):
  match mode reply:
    case "decode" C.Loaded{url,C.Styled{st,C.Group{a,b,children} <> Nil{}}}:
      Q.assert(Nat.is_eq(List.length(&2,C.Block,children),72n),"expected 72 cells")
    case "decode" _: IO.die(Unit,1,"unexpected document")
    case next data:
      h = H.visit(H.start(),D.Web{"https://httpbin.org/"})
      do IO<Unit>:
        s : B.State <- IO.pure(B.State,B.land(data,Test.page(B.initial(cfg)),h,cfg,False{}))
        draw(next,s,cfg,fs,start)

def run(args: List<String>, +fs: F.Fonts) -> IO(Unit):
  match args:
    case _ <> +name <> mode <> Nil{}:
      do IO<Unit>:
        Q.assert(String.eq(name,"grid") || String.eq(name,"flex"),"expected flex or grid")
        page : String <- IO.pure(String,Cards.page(name))
        start : Nat <- IO.now()
        data : String = Html.read(U.Abs{"https","httpbin.org",443,"/"},page)
        reply : C.Reply <- IO.pure(C.Reply,C.decode(String.lines("OK\thttps://httpbin.org/\n" ++ data)))
        layout(mode,reply,B.Config{"",fs,800,508,2},fs,start)
    case _: IO.die(Unit,1,"expected a layout and stop")

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    fs : F.Fonts <- F.prepared("build/reader/")
    run(args,fs)
