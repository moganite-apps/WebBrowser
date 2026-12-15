# Fresh process, same first frame in both modes. Print only after the window
# closes. The first focus change is a separate frame, outside the 44 actions.
import Base
import ./Bench.bend as B
import ./Desktop.bend as W
import ./Session.bend as S
import ./Pages.bend as D
import ./Trace.bend as T
import ./Paint.bend as P
import ./DrawProfile.bend as G
import ./DrawBench.bend as A
import ../reader/Bench.bend as V
import ../reader/Flow.bend as F
import ../redraw/Timing.bend as M
import ../redraw/Check.bend as Q
import ../redraw/Profile.bend as R

type Start is Data:
  Start{begin: Nat, fonts: Nat, window: Nat, scale: Nat, layout: Nat}

def report(t: Start, +open: M.Sample, +parts: G.Parts, +focus: M.Sample, +ms: U32, until: Nat) -> IO(Unit):
  Start{+a,+b,+c,+d,+e} = t
  do IO<Unit>:
    Q.assert(G.valid(parts,M.drawing(open)) && U32.is_eq((M.elapsed(e,a) + M.total(open) : U32),ms)
      && U32.is_eq((ms + M.total(focus) : U32),M.elapsed(until,a)),"opening clock accounting")
    IO.print(U32.show(M.elapsed(b,a)) ++ " " ++ U32.show(M.elapsed(c,b)) ++ " " ++ U32.show(M.elapsed(d,c))
      ++ " " ++ U32.show(M.elapsed(e,d)) ++ " " ++ R.raw(open) ++ " " ++ A.detail(parts) ++ " " ++ R.raw(focus))

def focus(size: Window & U32 & U32, +policy: P.Policy, s: S.Session, +cfg: S.Config, +mode: String,
  start: Start, open: M.Sample, parts: G.Parts, +ms: U32, tick: Nat) -> IO(Unit):
  (win,w,h) = size
  V.guard(U32.is_eq(w,1600) && U32.is_eq(h,1120),"focus size",win,handle => do IO<Unit>:
    sized : S.Session <- S.resized(s,cfg,800,2,508)
    next : S.Session <- S.batch(T.begin(),sized,cfg,508,2.0)
    ready : Nat <- IO.now()
    frame : P.Frame <- W.update(False{},P.enabled(policy,False{}),Pix{0},next,cfg,1600,1120)
    B.submit(frame,handle,tick,ready,D.Index{},x => out => drew => +end => f => do IO<Unit>:
      B.play(policy,T.repeat(4n),x,out,cfg,mode,ms,end,end,[])
      report(start,open,parts,f,ms,end)))

def submit(out: G.ResultFrame, win: Window, policy: P.Policy, cfg: S.Config, mode: String,
  start: Start, +ready: Nat) -> IO(Unit):
  G.ResultFrame{frame,marks} = out
  Start{+a,b,c,d,+e} = start
  B.submit(frame,win,e,ready,D.Index{},handle => next => drew => +tick => opening => do IO<Unit>:
    size : Window & U32 & U32 <- Window.size(handle)
    focus(size,policy,next,cfg,mode,Start{a,b,c,d,e},opening,G.parts(marks,ready,drew),M.elapsed(tick,a),tick))

def first(size: Window & U32 & U32, +policy: P.Policy, s: S.Session, +cfg: S.Config,
  mode: String, start: Start) -> IO(Unit):
  (win,w,h) = size
  V.guard(U32.is_eq(w,1600) && U32.is_eq(h,1120) && Bool.not(P.enabled(policy,True{})),
    "first frame must use original builder at 2x",win,handle => do IO<Unit>:
      sized : S.Session <- S.resized(s,cfg,800,2,508)
      next : S.Session <- S.batch([],sized,cfg,508,2.0)
      ready : Nat <- IO.now()
      out : G.ResultFrame <- G.draw(True{},next,cfg,1600,1120)
      submit(out,handle,policy,cfg,mode,start,ready))

def scaled(pair: Window & U32, policy: P.Policy, +cfg: S.Config, mode: String,
  a: Nat, b: Nat, c: Nat, d: Nat) -> IO(Unit):
  (win,u) = pair
  V.guard(U32.is_eq(u,2),"expected 2x",win,handle => do IO<Unit>:
    s : S.Session <- S.start(cfg,800,2,508)
    e : Nat <- IO.now()
    size : Window & U32 & U32 <- Window.size(handle)
    first(size,policy,s,cfg,mode,Start{a,b,c,d,e}))

def launch(policy: P.Policy, mode: String) -> IO(Unit):
  do IO<Unit>:
    a : Nat <- IO.now()
    fs : F.Fonts <- F.prepared("build/reader/")
    b : Nat <- IO.now()
    win : Window <- W.window()
    c : Nat <- IO.now()
    pair : Window & U32 <- Window.scale(win,True{})
    d : Nat <- IO.now()
    scaled(pair,policy,S.Config{"",fs,False{}},mode,a,b,c,d)

def args(xs: List<String>) -> IO(Unit):
  match xs:
    case _ <> "original" <> Nil{}:
      launch(P.Original{},"original")
    case _ <> "bins" <> Nil{}:
      launch(P.AfterOpen{},"bins")
    case _:
      IO.die(Unit,2,"Usage: Opening original|bins")

def main() -> IO(Unit):
  do IO<Unit>:
    xs : List<String> <- IO.args()
    args(xs)
