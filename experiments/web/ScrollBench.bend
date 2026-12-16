# Exercise smaller displacements and the fallback using the same binary.
# Process CPU, peak RSS and wall time are measured outside the program.
import Base
import ../reader/Paint.bend as Paint
import ./Scroll.bend as S
import ./View.bend as V
import ./Browser.bend as B
import ./TableTrace.bend as Table
import ./StyleBench.bend as Bench
import ./BrowseCheck.bend as T
import ../reader/Flow.bend as F
import ../navigation/History.bend as H
import ../redraw/Check.bend as Q
import ../redraw/Timing.bend as M

def walk(n: Nat, +use: Bool, +s: B.State, +cfg: B.Config, +fs: F.Fonts, f: V.Frame,
  +dy: F32, +i: U32, last: Nat) -> IO(Unit):
  match n f:
    case 0n frame:
      do IO<Unit>:
        kept : List<&2,Paint.Run> <- Bench.check(frame)
        Q.assert(F32.is_eq(H.scroll(T.history(s)),0.0),"unexpected position")
    case 1n+m V.Frame{old,runs}:
      d = Bool.pick(F32,((i % 32) < 16 : U32),(0.0 - dy : F32),dy)
      do IO<Unit>:
        +next : B.State <- B.control(Bench.page(s),Scroll{240.0,300.0,0.0,d},cfg,False{})
        frame : V.Frame <- IO.pure(V.Frame,S.draw(use,V.same_bar(s,next),s,old,next,fs,2,1600,1120,True{},runs))
        +now : Nat <- IO.now()
        IO.print("step " ++ U32.show(M.elapsed(now,last)))
        walk(m,use,next,cfg,fs,frame,dy,(i + 1 : U32),now)

def distance(kind: String) -> F32:
  match kind:
    case "small": 16.0
    case "medium": 48.0
    case "unaligned": 14.0
    case "table": 14.0
    case "tiny": 2.0
    case _: 128.0

def start(args: List<String>, +fs: F.Fonts) -> IO(Unit):
  match args:
    case _ <> +kind <> mode <> Nil{}:
      +cfg : B.Config = B.Config{"",fs,800,508,2}
      +s = Table.load(Bool.pick(String,String.eq(kind,"table"),"table","inline"),cfg)
      do IO<Unit>:
        f : V.Frame <- IO.pure(V.Frame,Bench.draw(s,fs,[]))
        now : Nat <- IO.now()
        walk(128n,String.eq(mode,"reuse"),s,cfg,fs,f,distance(kind),0,now)
    case _: IO.die(Unit,1,"expected step size and mode")

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    fs : F.Fonts <- F.prepared("build/reader/")
    start(args,fs)
