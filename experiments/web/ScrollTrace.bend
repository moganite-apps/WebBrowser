# Measure the 0.10.2 full body path in isolation. Match Footprint long,
# including its starting offset, toolbar cut and cached glyphs. Measure
# the gap between frames separately so printing cannot inflate a phase.
import Base
import ./Browser.bend as B
import ./View.bend as V
import ./Regions.bend as Regions
import ./Blit.bend as Blit
import ./TableTrace.bend as Table
import ./StyleBench.bend as Bench
import ./BrowseCheck.bend as T
import ../navigation/History.bend as H
import ../reader/Flow.bend as F
import ../reader/Paint.bend as R
import ../redraw/Check.bend as Q
import ../redraw/Timing.bend as M

def ms(a: Nat, b: Nat) -> String:
  " " ++ U32.show(M.elapsed(b,a))

def steps(n: Nat, +s: B.State, +cfg: B.Config, +fs: F.Fonts, f: V.Frame, +i: U32, last: Nat) -> IO(Unit):
  match n f:
    case 0n V.Frame{img,runs}:
      ref = T.pixels(V.draw(s,fs,2,1600,1120,False{},[]))
      do IO<Unit>:
        Q.assert(F32.is_eq(H.scroll(T.history(s)),0.0),"unexpected position")
        Q.assert(U32.is_zero(Q.diff(11n,img,ref,0,0,1600,1120)),"last frame differs")
    case 1n+m V.Frame{old,prev}:
      dy = Bool.pick(F32,((i % 32) < 16 : U32),(0.0 - 128.0 : F32),128.0)
      do IO<Unit>:
        +a : Nat <- IO.now()
        +next : B.State <- B.control(Bench.page(s),Scroll{240.0,300.0,0.0,dy},cfg,False{})
        Q.assert(V.same_bar(s,next) && V.reuse(s,next),"unexpected invalidation")
        strip : Image <- IO.pure(Image,V.toolbar(old,2,11n))
        +b : Nat <- IO.now()
        +runs : List<&2,R.Run> <- IO.pure(List<&2,R.Run>,V.prepare(next,2,1120,prev))
        +c : Nat <- IO.now()
        idx : Regions.Index <- IO.pure(Regions.Index,V.indexed(next,2,1600,1120,runs))
        +d : Nat <- IO.now()
        img : Image <- IO.pure(Image,V.area(5n,False{},idx,0,0,1600,1120))
        +e : Nat <- IO.now()
        body : Image = V.overlay(next,img,2,1600,1120)
        frame : V.Frame <- IO.pure(V.Frame,V.Frame{V.seam(11n,Blit.quadrants(strip),Blit.quadrants(body),104,2048),runs})
        +end : Nat <- IO.now()
        IO.print("phase" ++ ms(last,a) ++ ms(a,b) ++ ms(b,c) ++ ms(c,d) ++ ms(d,e) ++ ms(e,end))
        steps(m,next,cfg,fs,frame,(i + 1 : U32),end)

def start(args: List<String>, +fs: F.Fonts) -> IO(Unit):
  match args:
    case _ <> kind <> Nil{}:
      +cfg : B.Config = B.Config{"",fs,800,508,2}
      +s = Table.load(kind,cfg)
      do IO<Unit>:
        f : V.Frame <- IO.pure(V.Frame,Bench.draw(s,fs,[]))
        now : Nat <- IO.now()
        steps(128n,s,cfg,fs,f,0,now)
    case _: IO.die(Unit,1,"expected table or inline")

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    fs : F.Fonts <- F.prepared("build/reader/")
    start(args,fs)
