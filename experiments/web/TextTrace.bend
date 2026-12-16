# Run each stop in a fresh process. Peak RSS is cumulative through that
# stage. The controls change document length, viewport density or reuse.
import Base
import ./StyleBench.bend as Bench
import ./TextCount.bend as Count
import ./Browser.bend as B
import ./View.bend as V
import ./BrowseCheck.bend as T
import ./ImageCheck.bend as I
import ../reader/Flow.bend as F
import ../reader/Paint.bend as R
import ../navigation/History.bend as H
import ../navigation/Layout.bend as L
import ../navigation/Pages.bend as D
import ../redraw/Check.bend as Q
import ../redraw/Timing.bend as M
import ../../../UniiBots/native/window/Draw.bend as G

def mixed(n: Nat, css: String) -> String:
  "<!doctype html><head><style>" ++ Bench.css() ++ css
    ++ "</style></head><body><h1>One day by the sea</h1><a href='/two'>Next page</a>" ++ Bench.mixed(n) ++ "</body>"

def html(kind: String) -> String:
  match kind:
    case "short": mixed(24n,"")
    case "loose": mixed(48n,"p.copy{line-height:49px}")
    case "styled": Bench.fixture(Bench.sheet())
    case _: Bench.fixture("inline")

def load(kind: String, +cfg: B.Config) -> B.State:
  h = H.visit(H.start(),D.Web{"https://site.test/one"})
  B.land(Bench.reply(html(kind),False{}),Bench.page(B.initial(cfg)),h,cfg,False{})

def count(l: L.Layout) -> Nat:
  L.Layout{F.Page{x,h,rows},bs,n} = l
  Count.count(rows,0,0n)

def placed(ps: G.Prims) -> Bool:
  match ps:
    case G.PNil{}: False{}
    case _: True{}

def built(xs: G.Cells) -> Bool:
  match xs:
    case G.CQua{a,b,c,d}: True{}
    case _: False{}

def draw(stop: String, +s: B.State, fs: F.Fonts, +runs: List<&2,R.Run>) -> IO(Unit):
  match stop:
    case "glyphs": Q.assert(Bool.not(List.is_empty(&2,R.Run,runs)),"missing glyphs")
    case "commands": Q.assert(placed(V.commands(s,fs,2,1600,1120,runs)),"missing commands")
    case "bins": Q.assert(built(V.cells(True{},5n,V.commands(s,fs,2,1600,1120,runs),1600,1120)),"missing bins")
    case _: IO.die(Unit,1,"unknown stop")

# Fixed geometry, same page and toolbar throughout. The first two paths
# keep the entire old image alive through rasterization for comparison.
def advance(reuse: U32, s: B.State, next: B.State, fs: F.Fonts, old: V.Frame) -> V.Frame:
  match reuse old:
    case 0 V.Frame{img,runs}: V.repaint(img,next,2,1600,1120,5n,[])
    case 1 V.Frame{img,runs}: V.repaint(img,next,2,1600,1120,5n,runs)
    case _ frame: I.advance(s,next,fs,frame)

def verify(mode: U32, frame: V.Frame, s: B.State, fs: F.Fonts) -> IO(Unit):
  match mode:
    case 3:
      expected = T.pixels(V.draw(s,fs,2,1600,1120,False{},[]))
      Q.assert(U32.is_zero(Q.diff(11n,T.pixels(frame),expected,0,0,1600,1120)),"scroll pixel mismatch")
    case _: IO.pure(Unit,Unit{})

def scroll(n: Nat, +reuse: U32, +s: B.State, +cfg: B.Config, +fs: F.Fonts, last: V.Frame, prev: Nat) -> IO(Unit):
  match n:
    case 0n:
      do IO<Unit>:
        runs : List<&2,R.Run> <- Bench.check(last)
        Q.assert(F32.is_eq(H.scroll(T.history(s)),1024.0),"short scroll")
    case 1n+m:
      do IO<Unit>:
        +next : B.State <- B.control(Bench.page(s),Scroll{240.0,300.0,0.0,(0.0 - 128.0 : F32)},cfg,False{})
        +frame : V.Frame <- IO.pure(V.Frame,advance(reuse,s,next,fs,last))
        +now : Nat <- IO.now()
        verify(reuse,frame,next,fs)
        IO.print("step " ++ U32.show(M.elapsed(now,prev)))
        scroll(m,reuse,next,cfg,fs,frame,now)

def moving(reuse: U32, +s: B.State, cfg: B.Config, +fs: F.Fonts, first: V.Frame) -> IO(Unit):
  do IO<Unit>:
    now : Nat <- IO.now()
    scroll(16n,reuse,s,cfg,fs,first,now)

def paint(stop: String, +s: B.State, cfg: B.Config, +fs: F.Fonts) -> IO(Unit):
  match stop:
    case "layout": IO.print("chars " ++ Nat.show(count(I.layout(s))))
    case "first":
      do IO<Unit>:
        runs : List<&2,R.Run> <- Bench.check(Bench.draw(s,fs,[]))
        IO.print("chars " ++ Nat.show(count(I.layout(s))))
    case "cached": moving(1,s,cfg,fs,Bench.draw(s,fs,[]))
    case "fresh": moving(0,s,cfg,fs,Bench.draw(s,fs,[]))
    case "strip": moving(2,s,cfg,fs,Bench.draw(s,fs,[]))
    case "check": moving(3,s,cfg,fs,Bench.draw(s,fs,[]))
    case part: draw(part,s,fs,V.prepare(s,2,1120,[]))

def run(args: List<String>, +fs: F.Fonts) -> IO(Unit):
  match args:
    case _ <> +kind <> stop <> Nil{}:
      +cfg : B.Config = B.Config{"",fs,800,508,2}
      do IO<Unit>:
        Q.assert(List.contains(~String,~String.eq,["short","loose","styled","inline"],kind),"unknown document")
        begin : Nat <- IO.now()
        +first : B.State <- IO.pure(B.State,load(kind,cfg))
        Q.assert(String.eq(B.current(Bench.page(first)),"https://site.test/one"),"load failed")
        +ready : Nat <- IO.now()
        paint(stop,first,cfg,fs)
        end : Nat <- IO.now()
        IO.print("cost " ++ U32.show(M.elapsed(ready,begin)) ++ " " ++ U32.show(M.elapsed(end,ready)))
    case _: IO.die(Unit,1,"choose a document and stop")

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    fs : F.Fonts <- F.prepared("build/reader/")
    run(args,fs)
