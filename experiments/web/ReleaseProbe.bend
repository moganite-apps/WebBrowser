# Windowless 2x replay. "held" and "pinned" keep the old image live
# past the seam and consume it before the next event. "normal" and
# "phases" drop it at its usual last use. "long" uses the production
# renderer. A separate walk counts tree positions off clock.
import Base
import ./Browser.bend as B
import ./BrowseCheck.bend as Test
import ./ImageCheck.bend as I
import ./StyleBench.bend as Bench
import ./PhotoScrollBench.bend as Gallery
import ./GridBench.bend as Cards
import ./SvgPageCheck.bend as Page
import ./IconTrace.bend as Trace
import ./View.bend as V
import ./Scroll.bend as S
import ./WebLayout.bend as W
import ./Blit.bend as Blit
import ../navigation/History.bend as H
import ../reader/Flow.bend as F
import ../reader/Paint.bend as R
import ../redraw/Check.bend as Q

def consume(old: Image) -> Bool:
  match old:
    case Pix{p}: False{}
    case Qua{a,b,c,d}: True{}

# Count positions, including repeated references, not heap allocations.
def nodes(img: Image) -> U32:
  match img:
    case Pix{p}: 0
    case Qua{a,b,c,d}: (1 + nodes(a) + nodes(b) + nodes(c) + nodes(d) : U32)

def inspect(count: Bool, frame: V.Frame) -> IO(Unit):
  match count:
    case True{}: IO.print("nodes " ++ U32.show(nodes(Test.pixels(frame))))
    case False{}: IO.pure(Unit,Unit{})

def steps(n: Nat, +s: B.State, +cfg: B.Config, +fs: F.Fonts, frame: V.Frame,
  +i: U32, last: Nat, +held: Bool, +count: Bool) -> IO(Unit):
  match n frame:
    case 0n f:
      do IO<Unit>:
        end : V.Frame <- I.measured(f)
        Q.assert(F32.is_eq(H.scroll(Test.history(s)),0.0),"scroll position")
    case 1n+k V.Frame{+old,+prev}:
      dy = Bool.pick(F32,((i % 32) < 16 : U32),(0.0 - 14.0 : F32),14.0)
      do IO<Unit>:
        +next : B.State <- Gallery.move(s,cfg,dy)
        +p : U32 = F32.to_u32(H.scroll(Test.history(s)))
        +q : U32 = F32.to_u32(H.scroll(Test.history(next)))
        Q.assert(V.same_bar(s,next) && V.reuse(s,next) && U32.is_eq(Trace.visible(S.visible(next,1120)),0)
          && U32.is_eq((W.sub(p,q) + W.sub(q,p) : U32),7),"unexpected path")
        +runs : List<&2,R.Run> <- IO.pure(List<&2,R.Run>,V.prepare(next,2,1120,prev))
        +band : S.Band = S.Band{old,2048,((q - p) * 2 : U32),(120 + W.sub(p,q) * 2 : U32),(1104 - W.sub(q,p) * 2 : U32)}
        Q.assert(Trace.overlap(Trace.marks(next),prev,runs,p,q,band),"unsafe overlap")
        pin : Image <- IO.pure(Image,Bool.pick(Image,held,old,Pix{0}))
        +start : Nat <- IO.now()
        body : Image <- IO.pure(Image,S.paint(True{},band,next,runs,5n,1600,1120))
        +drawn : Nat <- IO.now()
        +result : V.Frame <- IO.pure(V.Frame,V.Frame{V.seam(11n,Blit.quadrants(old),Blit.quadrants(body),104,2048),runs})
        +joined : Nat <- IO.now()
        live : Bool <- IO.pure(Bool,consume(pin))
        +end : Nat <- IO.now()
        Q.assert(U32.is_eq(Bool.to_u32(held),Bool.to_u32(live)),"wrong frame lifetime")
        IO.print("phase " ++ U32.show(q) ++ Trace.ms(last,start) ++ Trace.ms(start,drawn)
          ++ Trace.ms(drawn,joined) ++ Trace.ms(joined,end))
        inspect(count,result)
        steps(k,next,cfg,fs,result,(i + 1 : U32),end,held,count)

def replay(phases: Bool, s: B.State, cfg: B.Config, fs: F.Fonts, frame: V.Frame, start: Nat) -> IO(Unit):
  match phases:
    case True{}: Trace.steps(1536n,s,cfg,fs,frame,0,start,False{})
    case False{}: Page.walk(1536n,s,cfg,fs,frame,0,start)

# Only the coordinator calls IO.sleep. Its two blocked intervals give
# Instruments a clock anchor at either end without instrumenting a frame.
def scheduled(phases: Bool, s: B.State, cfg: B.Config, fs: F.Fonts, frame: V.Frame) -> IO(Unit):
  do IO<Unit>:
    n : U32 <- IO.thread_count()
    IO.print("workers " ++ U32.show(n))
    IO.sleep(89)
    +start : Nat <- IO.now()
    replay(phases,s,cfg,fs,frame,start)
    stop : Nat <- IO.now()
    IO.sleep(151)
    IO.print("elapsed" ++ Trace.ms(start,stop))

def run(+mode: String, s: B.State, cfg: B.Config, fs: F.Fonts, frame: V.Frame, now: Nat) -> IO(Unit):
  match mode:
    case "schedule": scheduled(False{},s,cfg,fs,frame)
    case "stages": scheduled(True{},s,cfg,fs,frame)
    case "long": Page.walk(512n,s,cfg,fs,frame,0,now)
    # The phase clock separates logging between events from frame work.
    # Keep the longer pinned run separate, since it changes ownership.
    case "phases": Trace.steps(512n,s,cfg,fs,frame,0,now,False{})
    case "pinned": steps(512n,s,cfg,fs,frame,0,now,True{},False{})
    case next:
      do IO<Unit>:
        Q.assert(List.contains(~String,~String.eq,["held","normal","tree"],mode),"expected normal, held, tree, long, phases, pinned, schedule or stages")
        steps(128n,s,cfg,fs,frame,0,now,String.eq(mode,"held"),String.eq(next,"tree"))

def start(args: List<String>, +fs: F.Fonts) -> IO(Unit):
  match args:
    case _ <> +name <> mode <> Nil{}:
      +cfg : B.Config = B.Config{"",fs,800,508,2}
      do IO<Unit>:
        Q.assert(String.eq(name,"grid") || String.eq(name,"flex"),"expected grid or flex")
        +s : B.State <- IO.pure(B.State,I.open(Cards.page(name),cfg))
        f : V.Frame <- I.measured(Bench.draw(s,fs,[]))
        now : Nat <- IO.now()
        run(mode,s,cfg,fs,f,now)
    case _: IO.die(Unit,1,"expected layout and mode")

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    fs : F.Fonts <- F.prepared("build/reader/")
    start(args,fs)
