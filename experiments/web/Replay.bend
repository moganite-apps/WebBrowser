# No native window or input devices. Replay an address edit and 120 moves
# over the captured gallery. These clocks exclude Metal and presentation.
import Base
import ./KeyTrace.bend as K
import ./FrameTrace.bend as Trace
import ./ImageCheck.bend as I
import ./BrowseCheck.bend as Test
import ./View.bend as V
import ./Browser.bend as B
import ./Events.bend as E
import ../navigation/History.bend as H
import ../reader/Flow.bend as F
import ../redraw/Timing.bend as M
import ../redraw/Check.bend as Q

def report(name: String, start: Nat, +ready: Nat, drawn: Nat) -> IO(Unit):
  IO.print(name ++ " " ++ U32.show(M.elapsed(ready,start)) ++ " " ++ U32.show(M.elapsed(drawn,ready)))

def move(n: Nat, prev: V.Frame, +s: B.State, +cfg: B.Config, +fs: F.Fonts, +dy: F32) -> IO(Unit):
  match n:
    case 0n:
      ref = Test.pixels(V.draw(s,fs,2,1600,1120,True{},[]))
      do IO<Unit>:
        Q.assert(U32.is_eq(I.revision(s),2) && F32.is_eq(H.scroll(Test.history(s)),0.0),"replay state")
        Q.assert(U32.is_zero(Q.diff(11n,Test.pixels(prev),ref,0,0,1600,1120)),"last frame differs")
    case 1n+m:
      do IO<Unit>:
        IO.sleep(12)
        start : Nat <- IO.now()
        moved : B.State <- B.control(Test.page(s),Scroll{240.0,300.0,0.0,dy},cfg,False{})
        +next : B.State <- B.tick(moved,cfg)
        +ready : Nat <- IO.now()
        frame : V.Frame <- K.refresh(True{},s,next,fs,prev)
        drawn : Nat <- IO.now()
        report("move",start,ready,drawn)
        move(m,frame,next,cfg,fs,(0.0 - dy : F32))

def gallery(prev: V.Frame, +edited: B.State, +cfg: B.Config, +fs: F.Fonts) -> IO(Unit):
  do IO<Unit>:
    start : Nat <- IO.now()
    +first : B.State <- IO.pure(B.State,I.open(I.sample(),cfg))
    +loaded : B.State <- Trace.fixture(I.slots(first),False{},first)
    +ready : Nat <- IO.now()
    frame : V.Frame <- K.refresh(True{},edited,loaded,fs,prev)
    drawn : Nat <- IO.now()
    report("page",start,ready,drawn)
    move(120n,frame,loaded,cfg,fs,(0.0 - 14.0 : F32))

def run(+mode: String) -> IO(Unit):
  do IO<Unit>:
    Q.assert(String.eq(mode,"field") || String.eq(mode,"parallel"),"expected field or parallel")
    start : Nat <- IO.now()
    +fs : F.Fonts <- F.prepared("build/reader/")
    +cfg : B.Config = B.Config{"build/web/Rede",fs,800,508,2}
    +s : B.State <- IO.pure(B.State,B.initial(cfg))
    +ready : Nat <- IO.now()
    home : V.Frame <- IO.pure(V.Frame,V.draw(s,fs,2,1600,1120,False{},[]))
    +drawn : Nat <- IO.now()
    +edited : B.State <- IO.pure(B.State,E.type_text("a",s))
    +input : Nat <- IO.now()
    frame : V.Frame <- K.draw(mode,s,edited,fs,home)
    done : Nat <- IO.now()
    report("home",start,ready,drawn)
    report("edit",drawn,input,done)
    gallery(frame,edited,cfg,fs)

def args(xs: List<String>) -> IO(Unit):
  match xs:
    case _ <> mode <> Nil{}: run(mode)
    case _: IO.die(Unit,1,"expected field or parallel")

def main() -> IO(Unit):
  do IO<Unit>:
    xs : List<String> <- IO.args()
    args(xs)
