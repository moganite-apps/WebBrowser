# Isolate growth across multiple frames. Each invocation starts fresh.
# The first three stops retain visible glyphs between moves. Only the
# raster path also carries the old frame into the toolbar reuse path.
import Base
import ./Browser.bend as B
import ./View.bend as V
import ./StyleBench.bend as Bench
import ./TableTrace.bend as Table
import ./TextTrace.bend as Trace
import ./ImageCheck.bend as I
import ./BrowseCheck.bend as T
import ../navigation/History.bend as H
import ../reader/Flow.bend as F
import ../reader/Paint.bend as R
import ../redraw/Check.bend as Q
import ../redraw/Timing.bend as M

def step(mode: String, s: B.State, +next: B.State, fs: F.Fonts, f: V.Frame) -> IO(V.Frame):
  match mode f:
    case "paint" old: IO.pure(V.Frame,I.advance(s,next,fs,old))
    case part V.Frame{img,prev}:
      +runs = V.prepare(next,2,1120,prev)
      do IO<V.Frame>:
        Trace.draw(part,next,fs,runs)
        return V.Frame{Pix{0},runs}

def moves(n: Nat, +mode: String, +s: B.State, +cfg: B.Config, +fs: F.Fonts, f: V.Frame,
  +i: U32, prev: Nat) -> IO(Unit):
  match n:
    case 0n:
      top = Bool.pick(F32,U32.is_zero((i % 32 : U32)),0.0,1024.0)
      Q.assert(F32.is_eq(H.scroll(T.history(s)),top),"wrong final offset")
    case 1n+m:
      dy = Bool.pick(F32,((i % 32) < 16 : U32),(0.0 - 128.0 : F32),128.0)
      do IO<Unit>:
        +next : B.State <- B.control(Bench.page(s),Scroll{240.0,300.0,0.0,dy},cfg,False{})
        frame : V.Frame <- step(mode,s,next,fs,f)
        +now : Nat <- IO.now()
        IO.print("step " ++ U32.show(M.elapsed(now,prev)))
        moves(m,mode,next,cfg,fs,frame,(i + 1 : U32),now)

def initial(mode: String, +s: B.State, +fs: F.Fonts) -> IO(V.Frame):
  match mode:
    case "paint": IO.pure(V.Frame,Bench.draw(s,fs,[]))
    case part: step(part,s,s,fs,V.Frame{Pix{0},[]})

def begin(len: Nat, +mode: String, +s: B.State, cfg: B.Config, +fs: F.Fonts) -> IO(Unit):
  do IO<Unit>:
    first : V.Frame <- initial(mode,s,fs)
    now : Nat <- IO.now()
    moves(len,mode,s,cfg,fs,first,0,now)

def run(stop: String, +kind: String, +cfg: B.Config, +fs: F.Fonts) -> IO(Unit):
  match stop:
    case "back": Bench.run(kind,cfg,fs)
    case "strip": Table.run(kind,"strip",cfg,fs)
    case "first": Table.run(kind,"first",cfg,fs)
    case "long": begin(128n,"paint",Table.load(kind,cfg),cfg,fs)
    case part: begin(16n,part,Table.load(kind,cfg),cfg,fs)

def start(args: List<String>, +fs: F.Fonts) -> IO(Unit):
  match args:
    case _ <> kind <> stop <> Nil{}: run(stop,kind,B.Config{"",fs,800,508,2},fs)
    case _: IO.die(Unit,1,"expected fixture and stop")

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    fs : F.Fonts <- F.prepared("build/reader/")
    start(args,fs)
