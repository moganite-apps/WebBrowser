# One process, one 2x window, four cycles. Consecutive boundaries include all slow frames.
import Base
import ./Session.bend as S
import ./Controls.bend as C
import ./Pages.bend as D
import ./Desktop.bend as W
import ./Trace.bend as T
import ./Paint.bend as P
import ../reader/Bench.bend as B
import ../reader/Flow.bend as F
import ../redraw/Profile.bend as R
import ../redraw/Check.bend as Q
import ../redraw/Timing.bend as M

def report(mode: String, startup: U32, +total: U32, +samples: List<&2,M.Sample>) -> IO(Unit):
  fields = List.foldr(~&2,~M.Sample,~List<&2,String>,~(s => tail => R.raw(s) <> tail),samples,[])
  do IO<Unit>:
    n : U32 <- IO.thread_count()
    Q.assert(Nat.is_eq(List.length(&2,M.Sample,samples),44n) && U32.is_eq(M.wall(samples),total),"trace accounting")
    IO.print(mode ++ " " ++ U32.show(n) ++ " " ++ U32.show(startup) ++ " " ++ U32.show(total))
    IO.print(String.join(fields," "))

def submit(f: P.Frame, win: Window, start: Nat, ready: Nat, target: D.Route,
  k: Window -> S.Session -> Nat -> Nat -> M.Sample -> IO(Unit)) -> IO(Unit):
  P.Frame{+s,image} = f
  do IO<Unit>:
    +drew : Nat <- IO.now()
    pair : Window & Image & List<Event> <- Window.frame(win,image)
    shown : Nat <- IO.now()
    B.unpack(pair, handle => B.guard(D.same(S.route(s),target),"route mismatch",handle,w => do IO<Unit>:
      +end : Nat <- IO.now()
      k(w,s,drew,end,M.split(start,ready,drew,shown,end))))

def prepare(size: Window & U32 & U32, s: S.Session, +cfg: S.Config, code: U32,
  k: Window -> S.Session -> IO(Unit)) -> IO(Unit):
  (win,w,h) = size
  B.guard(U32.is_eq(w,1600) && U32.is_eq(h,1120),"window changed",win,handle => do IO<Unit>:
    sized : S.Session <- S.resized(s,cfg,800,2,508)
    next : S.Session <- S.batch([Key{code,True{}}],sized,cfg,508,2.0)
    k(handle,next))

def play(+policy: P.Policy, xs: List<&2,T.Step>, win: Window, s: S.Session, +cfg: S.Config, mode: String,
  ms: U32, start: Nat, tick: Nat, rows: List<&2,M.Sample>) -> IO(Unit):
  match xs:
    case Nil{}:
      do IO<Unit>:
        Window.close(win)
        report(mode,ms,M.elapsed(tick,start),List.reverse(&2,M.Sample,rows))
    case T.Step{code,target} <> tail:
      do IO<Unit>:
        size : Window & U32 & U32 <- Window.size(win)
        prepare(size,s,cfg,code,w => ready => do IO<Unit>:
          before : Nat <- IO.now()
          f : P.Frame <- IO.pure(P.Frame,P.redraw(P.enabled(policy,False{}),ready,cfg,1600,1120))
          submit(f,w,tick,before,target,handle => next => drew => t => sample =>
            play(policy,tail,handle,next,cfg,mode,ms,start,t,sample <> rows)))

def focus(policy: P.Policy, win: Window, f: P.Frame, xs: List<Event>, +cfg: S.Config, start: Nat,
  k: Window -> S.Session -> S.Config -> U32 -> Nat -> IO(Unit)) -> IO(Unit):
  B.guard(B.undisturbed(xs),"opening interrupted",win,handle => do IO<Unit>:
    first : Nat <- IO.now()
    size : Window & U32 & U32 <- Window.size(handle)
    W.present(policy,size,f,1600,1120,T.begin(),cfg,2,w => focused => width => height => events =>
      B.guard(B.undisturbed(events) && U32.is_eq(width,1600) && U32.is_eq(height,1120),"focus interrupted",w,
        h => do IO<Unit>:
          tick : Nat <- IO.now()
          k(h,P.session(focused),cfg,M.elapsed(first,start),tick))))

def first(+policy: P.Policy, pair: Window & U32, +cfg: S.Config, start: Nat,
  k: Window -> S.Session -> S.Config -> U32 -> Nat -> IO(Unit)) -> IO(Unit):
  (win,u) = pair
  B.guard(U32.is_eq(u,2),"expected 2x",win,handle => do IO<Unit>:
    s : S.Session <- S.start(cfg,800,2,508)
    size : Window & U32 & U32 <- Window.size(handle)
    W.present(policy,size,P.Frame{s,Pix{0}},0,0,[],cfg,2,w => out => width => height => xs =>
      focus(policy,w,out,xs,cfg,start,k)))

def launch_with(policy: P.Policy, reuse: Bool, k: Window -> S.Session -> S.Config -> U32 -> Nat -> IO(Unit)) -> IO(Unit):
  do IO<Unit>:
    start : Nat <- IO.now()
    fs : F.Fonts <- F.prepared("build/reader/")
    win : Window <- W.window()
    pair : Window & U32 <- Window.scale(win,True{})
    first(policy,pair,S.Config{"",fs,reuse},start,k)

def launch(reuse: Bool, k: Window -> S.Session -> S.Config -> U32 -> Nat -> IO(Unit)) -> IO(Unit):
  launch_with(P.Original{},reuse,k)

def run(+policy: P.Policy, mode: String, reuse: Bool) -> IO(Unit):
  launch_with(policy,reuse,w => s => cfg => ms => +tick =>
    play(policy,T.repeat(4n),w,s,cfg,mode,ms,tick,tick,[]))

def variant(args: List<String>, mode: String, reuse: Bool) -> IO(Unit):
  match args:
    case Nil{}:
      run(P.Original{},mode,reuse)
    case "bins" <> Nil{}:
      run(P.AfterOpen{},mode,reuse)
    case "single" <> Nil{}:
      run(P.Always{},mode,reuse)
    case _:
      IO.die(Unit,2,"Usage: bench reload|reuse [bins|single]")

def args(xs: List<String>) -> IO(Unit):
  match xs:
    case _ <> "reload" <> rest:
      variant(rest,"reload",False{})
    case _ <> "reuse" <> rest:
      variant(rest,"reuse",True{})
    case _:
      IO.die(Unit,2,"Usage: bench reload|reuse [bins|single]")

def main() -> IO(Unit):
  do IO<Unit>:
    xs : List<String> <- IO.args()
    args(xs)
