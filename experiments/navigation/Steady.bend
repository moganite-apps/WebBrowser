# Confirm frame times in the same window, with no clocks inside the painter.
# Alternate whole 11-action cycles in ABBA BAAB order and invert on request.
import Base
import ./Bench.bend as B
import ./Trace.bend as T
import ./Session.bend as S
import ./Paint.bend as P
import ./DrawProfile.bend as G
import ./Review.bend as N
import ../redraw/Timing.bend as M
import ../redraw/Profile.bend as R
import ../redraw/Check.bend as Q

def print_group(name: String, +rows: List<&2,M.Sample>) -> IO(Unit):
  raw = List.foldr(~&2,~M.Sample,~List<&2,String>,~(s => tail => R.raw(s) <> tail),rows,[])
  +steps = T.repeat(8n)
  do IO<Unit>:
    Q.assert(Nat.is_eq(List.length(&2,M.Sample,rows),88n),"cycle count")
    IO.print(name)
    IO.print(String.join(raw," "))
    M.summary(rows)
    IO.print(M.report(~M.total,"back",N.select(steps,rows,63234)))
    IO.print(M.report(~M.total,"scroll",N.select(steps,rows,63233)))

def play(xs: List<&2,T.Step>, win: Window, s: S.Session, +cfg: S.Config, +reverse: Bool, +i: U32,
  start: Nat, +tick: Nat, +a: List<&2,M.Sample>, +b: List<&2,M.Sample>) -> IO(Unit):
  match xs:
    case Nil{}:
      do IO<Unit>:
        Window.close(win)
        Q.assert(U32.is_eq((M.wall(a) + M.wall(b) : U32),M.elapsed(tick,start)),"wall time")
        IO.print(Bool.pick(String,reverse,"bins first","original first"))
        print_group("original",List.reverse(&2,M.Sample,a))
        print_group("bins",List.reverse(&2,M.Sample,b))
    case T.Step{key,to} <> rest:
      +fast = Bool.not(U32.is_eq(Bool.to_u32(G.detailed(i)),Bool.to_u32(reverse)))
      do IO<Unit>:
        size : Window & U32 & U32 <- Window.size(win)
        B.prepare(size,s,cfg,key,handle => ready => do IO<Unit>:
          before : Nat <- IO.now()
          frame : P.Frame <- IO.pure(P.Frame,P.redraw(fast,ready,cfg,1600,1120))
          B.submit(frame,handle,tick,before,to,x => next => drew => end => +row =>
            play(rest,x,next,cfg,reverse,(i + 1 : U32),start,end,
              Bool.pick(List<&2,M.Sample>,fast,a,row <> a),Bool.pick(List<&2,M.Sample>,fast,row <> b,b))))

def run(reverse: Bool) -> IO(Unit):
  B.launch(False{},win => s => cfg => ms => +tick =>
    play(T.repeat(16n),win,s,cfg,reverse,1,tick,tick,[],[]))

def args(xs: List<String>) -> IO(Unit):
  match xs:
    case _ <> "original" <> Nil{}:
      run(False{})
    case _ <> "bins" <> Nil{}:
      run(True{})
    case _:
      IO.die(Unit,2,"Usage: Steady original|bins")

def main() -> IO(Unit):
  do IO<Unit>:
    xs : List<String> <- IO.args()
    args(xs)
