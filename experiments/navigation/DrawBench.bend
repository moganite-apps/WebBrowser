# Same opening, inputs, routes and presentation as Bench. Record only clock
# boundaries and counters while the window is open. Format after closing it.
import Base
import ./Bench.bend as B
import ./Session.bend as S
import ./Pages.bend as D
import ./Trace.bend as T
import ./DrawProfile.bend as G
import ../redraw/Check.bend as Q
import ../redraw/Timing.bend as M
import ../redraw/Profile.bend as R

type Row is Data:
  Row{index: U32, code: U32, route: D.Route, frame: M.Sample, parts: G.Parts}

def detail(p: G.Parts) -> String:
  match p:
    case G.Control{}:
      "-"
    case G.Split{a,b,c,d,e}:
      U32.show(a) ++ "/" ++ U32.show(b) ++ "/" ++ U32.show(c) ++ "/" ++ U32.show(d) ++ "/" ++ U32.show(e)

def format(r: Row) -> String:
  Row{i,key,to,f,p} = r
  U32.show(i) ++ " " ++ U32.show(key) ++ " " ++ D.file(to) ++ " " ++ R.raw(f) ++ " " ++ detail(p)

def print_rows(xs: List<&2,Row>, wall: U32, sum: U32) -> IO(Unit):
  match xs:
    case Nil{}:
      Q.assert(U32.is_eq(wall,sum),"whole frame accounting")
    case Row{i,key,to,+f,+p} <> rest:
      do IO<Unit>:
        Q.assert(G.valid(p,M.drawing(f)),"draw accounting")
        IO.print(format(Row{i,key,to,f,p}))
        print_rows(rest,wall,(sum + M.total(f) : U32))

def report(mode: String, ms: U32, +wall: U32, +rows: List<&2,Row>) -> IO(Unit):
  do IO<Unit>:
    workers : U32 <- IO.thread_count()
    Q.assert(Nat.is_eq(List.length(&2,Row,rows),176n),"incomplete trace")
    IO.print(mode ++ " " ++ U32.show(workers) ++ " " ++ U32.show(ms) ++ " " ++ U32.show(wall))
    print_rows(List.reverse(&2,Row,rows),wall,0)

def submit(out: G.ResultFrame, w: Window, +i: U32, key: U32, +to: D.Route, tick: Nat, +before: Nat,
  k: Window -> S.Session -> Nat -> Row -> IO(Unit)) -> IO(Unit):
  G.ResultFrame{f,marks} = out
  B.submit(f,w,tick,before,to,handle => next => drew => end => sample =>
    k(handle,next,end,Row{i,key,to,sample,G.parts(marks,before,drew)}))

def play(xs: List<&2,T.Step>, win: Window, s: S.Session, +cfg: S.Config, mode: String,
  ms: U32, start: Nat, tick: Nat, +i: U32, rows: List<&2,Row>) -> IO(Unit):
  match xs:
    case Nil{}:
      do IO<Unit>:
        Window.close(win)
        report(mode,ms,M.elapsed(tick,start),rows)
    case T.Step{+key,to} <> rest:
      split = G.detailed(i)
      do IO<Unit>:
        size : Window & U32 & U32 <- Window.size(win)
        B.prepare(size,s,cfg,key,handle => ready => do IO<Unit>:
          before : Nat <- IO.now()
          out : G.ResultFrame <- G.draw(split,ready,cfg,1600,1120)
          submit(out,handle,i,key,to,tick,before,w => next => end => r =>
            play(rest,w,next,cfg,mode,ms,start,end,(i + 1 : U32),r <> rows)))

def run(mode: String, reuse: Bool) -> IO(Unit):
  B.launch(reuse,w => s => cfg => ms => +tick =>
    play(T.repeat(16n),w,s,cfg,mode,ms,tick,tick,1,[]))

def args(xs: List<String>) -> IO(Unit):
  match xs:
    case _ <> "reload" <> Nil{}:
      run("reload",False{})
    case _ <> "reuse" <> Nil{}:
      run("reuse",True{})
    case _:
      IO.die(Unit,2,"Usage: DrawBench reload|reuse")

def main() -> IO(Unit):
  do IO<Unit>:
    xs : List<String> <- IO.args()
    args(xs)
