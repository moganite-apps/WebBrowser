# Isolate the input to draw on frame 20 of the original reuse trace.
# Each iteration starts from the same pre-draw session, without a line cache.
import Base
import ./Trace.bend as T
import ./Session.bend as S
import ./Paint.bend as P
import ./Pages.bend as D
import ./DrawCheck.bend as C
import ./DrawBench.bend as B
import ./DrawProfile.bend as G
import ./PaintCheck.bend as V
import ../reader/Flow.bend as F
import ../redraw/Check.bend as Q
import ../redraw/Timing.bend as M

def advance(steps: List<&2,T.Step>, s: S.Session, +cfg: S.Config) -> IO(S.Session):
  match steps:
    case Nil{}:
      IO.pure(S.Session,s)
    case T.Step{key,target} <> rest:
      do IO<S.Session>:
        +next : S.Session <- S.input(Key{key,True{}},s,cfg,508,2.0)
        Q.assert(D.same(S.route(next),target),"replay destination")
        advance(rest,P.session(P.draw(next,cfg,1600,1120)),cfg)

type Sample is Data:
  Sample{ms: U32, phases: G.Parts}

def verify(out: G.ResultFrame, reference: P.Frame, +a: Nat, +b: Nat) -> IO(Sample):
  G.ResultFrame{frame,marks} = out
  +p = G.parts(marks,a,b)
  +ms = M.elapsed(b,a)
  do IO<Sample>:
    Q.assert(G.valid(p,ms),"stage sum")
    Q.assert(U32.is_zero(V.diff(frame,reference,1600,1120)),"redraw differs")
    return Sample{ms,p}

def report(xs: List<&2,Sample>, +i: U32) -> IO(Unit):
  match xs:
    case Nil{}:
      Q.assert(U32.is_eq(i,257),"missing sample")
    case Sample{ms,p} <> tail:
      do IO<Unit>:
        IO.print(U32.show(i) ++ " " ++ U32.show(ms) ++ " " ++ B.detail(p))
        report(tail,(i + 1 : U32))

def repeat(n: Nat, +s: S.Session, +cfg: S.Config, +reference: P.Frame, rows: List<&2,Sample>) -> IO(Unit):
  match n:
    case 0n:
      report(List.reverse(&2,Sample,rows),1)
    case 1n+m:
      do IO<Unit>:
        a : Nat <- IO.now()
        out : G.ResultFrame <- G.draw(True{},s,cfg,1600,1120)
        b : Nat <- IO.now()
        sample : Sample <- verify(out,reference,a,b)
        repeat(m,s,cfg,reference,sample <> rows)

def back(+cfg: S.Config) -> IO(S.Session):
  do IO<S.Session>:
    s : S.Session <- S.start(cfg,800,2,508)
    x : S.Session <- S.batch(T.begin(),P.session(P.draw(s,cfg,1600,1120)),cfg,508,2.0)
    +prev : S.Session <- advance(List.take(&2,T.Step,T.repeat(2n),19n),P.session(P.draw(x,cfg,1600,1120)),cfg)
    Q.assert(D.same(S.route(prev),D.Market{}) && C.index_miss(prev),"expected market and index miss")
    +cold : S.Session <- S.input(Key{63234,True{}},prev,cfg,508,2.0)
    Q.assert(D.same(S.route(cold),D.Index{}) && Nat.is_eq(C.line_count(cold),0n),"expected fresh index runs")
    return cold

def main() -> IO(Unit):
  do IO<Unit>:
    fs : F.Fonts <- F.prepared("build/reader/")
    +cfg : S.Config = S.Config{"",fs,True{}}
    +cold : S.Session <- back(cfg)
    reference : P.Frame <- IO.pure(P.Frame,P.draw(cold,cfg,1600,1120))
    repeat(256n,cold,cfg,reference,[])
