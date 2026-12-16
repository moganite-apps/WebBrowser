# Windowless gallery replay using the original decoded PNG and JPEG.
# Only the initial fixture reads files. Every slot has a cached result.
import Base
import ./Scroll.bend as S
import ./Browser.bend as B
import ./Gallery.bend as G
import ./Photo.bend as T
import ./View.bend as V
import ./ImageCheck.bend as I
import ./FrameTrace.bend as Trace
import ./StyleBench.bend as Bench
import ./BrowseCheck.bend as Test
import ../reader/Flow.bend as F
import ../navigation/History.bend as H
import ../redraw/Check.bend as Q
import ../redraw/Timing.bend as M

def pair() -> String:
  "<a href='/next'><img width='112' height='112' alt='PNG' src='png'></a>"
    ++ "<p>Um PNG com link e uma fotografia em JPEG.</p><img width='240' height='178' alt='JPEG' src='jpeg'>"

def markup(dense: Bool) -> String:
  "<!doctype html><head><base href='/image/'><style>"
    ++ "body{margin:28px auto;max-width:620px;background:#fbfaf5;color:#183733;font-size:18px;line-height:26px}"
    ++ "h1{margin:12px 0;font-size:34px;line-height:44px}p{margin:12px 0}img{margin:4px auto}a{color:#086554}"
    ++ "</style></head><body><h1>Imagens na página</h1>" ++ pair()
    ++ Bool.pick(String,dense,pair() ++ pair() ++ pair(),"") ++ Bench.paragraphs(24n,"N") ++ "</body>"

def cached(g: G.State, slots: List<&2,T.Slot>) -> Bool:
  G.State{xs,j,v} = g
  Maybe.is_none(&2,T.Slot,G.next(slots,xs))

def load(dense: Bool, cfg: B.Config) -> IO(B.State):
  +s = I.open(markup(dense),cfg)
  do IO<B.State>:
    +loaded : B.State <- Trace.fixture(I.slots(s),False{},s)
    Q.assert(cached(B.gallery(Test.page(loaded)),I.slots(loaded)),"uncached image in offline replay")
    return loaded

# A wheel event wakes the gallery. As in the app, only poll a job
# that was already pending before consuming the event.
def move(+s: B.State, +cfg: B.Config, dy: F32) -> IO(B.State):
  do IO<B.State>:
    +moved : B.State <- B.control(Test.page(s),Scroll{240.0,300.0,0.0,dy},cfg,False{})
    Bool.pick(IO(B.State),B.pending(s),B.tick(moved,cfg),IO.pure(B.State,moved))

# A separate timing mode omits the final independent raster so its
# temporary bins and comparison tree cannot set the process memory peak.
def finish(check: Bool, s: B.State, fs: F.Fonts, f: V.Frame) -> IO(Unit):
  match check:
    case True{}:
      ref = Test.pixels(V.draw(s,fs,2,1600,1120,False{},[]))
      Q.assert(U32.is_zero(Q.diff(11n,Test.pixels(f),ref,0,0,1600,1120)),"final gallery frame")
    case False{}:
      do IO<Unit>:
        last : V.Frame <- I.measured(f)
        return Unit{}

def walk(n: Nat, +use: Bool, +check: Bool, +s: B.State, +cfg: B.Config, +fs: F.Fonts, f: V.Frame,
  +dy: F32, +i: U32, last: Nat) -> IO(Unit):
  match n f:
    case 0n frame:
      do IO<Unit>:
        Q.assert(U32.is_eq(I.revision(s),2) && F32.is_eq(H.scroll(Test.history(s)),0.0),"gallery state")
        finish(check,s,fs,frame)
    case 1n+m V.Frame{old,runs}:
      d = Bool.pick(F32,((i % 32) < 16 : U32),(0.0 - dy : F32),dy)
      do IO<Unit>:
        +next : B.State <- move(s,cfg,d)
        frame : V.Frame <- IO.pure(V.Frame,S.draw(use,V.same_bar(s,next),s,old,next,fs,2,1600,1120,True{},runs))
        +now : Nat <- IO.now()
        IO.print("step " ++ U32.show(M.elapsed(now,last)))
        walk(m,use,check,next,cfg,fs,frame,dy,(i + 1 : U32),now)

def distance(kind: String) -> F32:
  match kind:
    case "aligned": 16.0
    case "long": 128.0
    case _: 14.0

def start(args: List<String>, +fs: F.Fonts) -> IO(Unit):
  match args:
    case _ <> +kind <> +mode <> Nil{}:
      +cfg : B.Config = B.Config{"",fs,800,508,2}
      do IO<Unit>:
        Q.assert(List.contains(~String,~String.eq,["gallery","dense","aligned","long"],kind),"unknown gallery")
        Q.assert(List.contains(~String,~String.eq,["full","reuse","base","scroll"],mode),"unknown mode")
        +begin : Nat <- IO.now()
        +s : B.State <- load(Bool.not(String.eq(kind,"gallery")),cfg)
        +ready : Nat <- IO.now()
        f : V.Frame <- IO.pure(V.Frame,Bench.draw(s,fs,[]))
        +now : Nat <- IO.now()
        IO.print("load " ++ U32.show(M.elapsed(ready,begin)) ++ " paint " ++ U32.show(M.elapsed(now,ready)))
        use : Bool = String.eq(mode,"reuse") || String.eq(mode,"scroll")
        check : Bool = String.eq(mode,"full") || String.eq(mode,"reuse")
        walk(128n,use,check,s,cfg,fs,f,distance(kind),0,now)
    case _: IO.die(Unit,1,"expected gallery and mode")

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    fs : F.Fonts <- F.prepared("build/reader/")
    start(args,fs)
