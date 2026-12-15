# Measure the same moving path as WindowBench. Keep the desktop loop and
# the original benchmark free of probes. Buffer every sample until close.
import Base
import ./Scene.bend as S
import ./Paint.bend as P
import ./Desktop.bend as D
import ./Trace.bend as T
import ./WindowBench.bend as W
import ./Timing.bend as M
import ./Check.bend as C

type Mode is Data:
  Full{}
  Partial{}
  Reuse{}

type Run is Data:
  Run{mode: Mode, ms: U32, rows: List<&2, M.Sample>}

def name(mode: Mode) -> String:
  match mode:
    case Full{}:
      "full"
    case Partial{}:
      "partial"
    case Reuse{}:
      "reuse"

# The control resubmits one real scene without the desktop's idle sleep.
def paint(mode: Mode, old: Image, prev: S.View, next: S.View) -> IO(Image):
  match mode:
    case Full{}:
      D.draw(False{}, False{}, old, prev, next)
    case Partial{}:
      D.draw(False{}, True{}, old, prev, next)
    case Reuse{}:
      IO.pure(Image, old)

def target(mode: Mode, u: U32, p: U32) -> S.View:
  match mode:
    case Reuse{}:
      T.first(u)
    case _:
      T.base(u, p)

def frame(sized: Window & U32 & U32, +mode: Mode, old: Image, prev: S.View, +next: S.View,
  start: Nat, done: Window -> Image -> Nat -> M.Sample -> IO(Unit)) -> IO(Unit):
  (win, +w, h) = sized
  S.View{width, height, u, p} = next
  W.guard(U32.is_eq(w, width) && U32.is_eq(h, height), win, handle => do IO<Unit>:
    before : Nat <- IO.now()
    image : Image <- paint(mode, old, prev, next)
    painted : Nat <- IO.now()
    shown : Window & Image & List<Event> <- Window.frame(handle, image)
    presented : Nat <- IO.now()
    D.next_event(shown, D.Input{p, False{}, False{}, False{}}, w, window => out => input =>
      W.guard(W.live(input), window, live => do IO<Unit>:
        +end : Nat <- IO.now()
        done(live, out, end, M.split(start, before, painted, presented, end)))))

# The end of one frame starts the next. Setup therefore includes loop
# bookkeeping, size and bounds checks. No time disappears between frames.
def play(xs: List<&2, U32>, win: Window, im: Image, prev: S.View, +mode: Mode, +u: U32,
  tick: Nat, acc: List<&2, M.Sample>, done: Window -> Image -> Nat -> List<&2, M.Sample> -> IO(Unit)) -> IO(Unit):
  match xs:
    case Nil{}:
      done(win, im, tick, List.reverse(&2, M.Sample, acc))
    case p <> rest:
      +next = target(mode, u, p)
      do IO<Unit>:
        sized : Window & U32 & U32 <- Window.size(win)
        frame(sized, mode, im, prev, next, tick, handle => out => end => row =>
          play(rest, handle, out, next, mode, u, end, row <> acc, done))

def paths(n: Nat) -> List<&2, U32>:
  match n:
    case 0n:
      []
    case 1n+m:
      List.append(&2, U32, T.path(), paths(m))

def block(+mode: Mode, +u: U32, win: Window, im: Image,
  done: Window -> Image -> Run -> IO(Unit)) -> IO(Unit):
  steps = paths(5n)
  do IO<Unit>:
    warm : Nat <- IO.now()
    play(T.path(), win, im, T.first(u), mode, u, warm, [], w => ready => t => skipped => do IO<Unit>:
      +start : Nat <- IO.now()
      play(steps, w, ready, T.first(u), mode, u, start, [], handle => out => stop => rows =>
        done(handle, out, Run{mode, M.elapsed(stop, start), rows})))

def raw(s: M.Sample) -> String:
  M.Sample{a, b, c, d} = s
  U32.show(a) ++ "/" ++ U32.show(b) ++ "/" ++ U32.show(c) ++ "/" ++ U32.show(d)

def trace(count: Nat, rows: List<&2, M.Sample>) -> IO(Unit):
  match count:
    case 0n:
      IO.pure(Unit, Unit{})
    case 1n+m:
      +xs = rows
      +n = List.length(&2, U32, T.path())
      line = List.foldr(~&2, ~M.Sample, ~List<&2, String>, ~(s => rest => raw(s) <> rest),
        List.take(&2, M.Sample, xs, n), [])
      do IO<Unit>:
        IO.print(String.join(line, " "))
        trace(m, List.drop(&2, M.Sample, xs, n))

def report(run: Run) -> IO(Unit):
  Run{mode, +ms, +rows} = run
  +n = U32.from_nat(List.length(&2, M.Sample, rows))
  do IO<Unit>:
    C.assert(U32.is_eq(n, 120) && U32.is_eq(M.wall(rows), ms), "frame count or wall time")
    IO.print("mode=" ++ name(mode) ++ " frames=" ++ U32.show(n) ++ " elapsed_ms=" ++ U32.show(ms))
    M.summary(rows)
    trace(5n, rows)

def series(modes: List<&2, Mode>, +u: U32, win: Window, im: Image,
  acc: List<&2, Run>, finish: List<&2, Run> -> IO(Unit)) -> IO(Unit):
  match modes:
    case Nil{}:
      do IO<Unit>:
        Window.close(win)
        C.assert(U32.is_zero(C.compare(T.first(u), im, P.full(T.first(u)))), "final frame")
        finish(List.reverse(&2, Run, acc))
    case +mode <> rest:
      block(mode, u, win, im, w => out => run => series(rest, u, w, out, run <> acc, finish))

def ready(pair: Window & U32, wanted: U32, modes: List<&2, Mode>,
  finish: List<&2, Run> -> IO(Unit)) -> IO(Unit):
  (window, +u) = pair
  W.guard(U32.is_eq(u, wanted), window, w => do IO<Unit>:
    threads : U32 <- IO.thread_count()
    IO.print("scale=" ++ U32.show(u) ++ " threads=" ++ U32.show(threads) ++ " ms=setup/draw/present/events")
    first : Image <- IO.pure(Image, P.full(T.first(u)))
    series(modes, u, w, first, [], finish))

def run(+u: U32, modes: List<&2, Mode>, finish: List<&2, Run> -> IO(Unit)) -> IO(Unit):
  do IO<Unit>:
    w : Window <- D.open()
    win : Window <- Window.set_title(w, "Bend Browser    /    Frame profile    ·    Esc to stop")
    info : Window & U32 <- Window.scale(win, U32.is_eq(u, 2))
    ready(info, u, modes, finish)

def reports(runs: List<&2, Run>) -> IO(Unit):
  List.for_each(~&2, ~Run, ~report, runs)

def usage() -> IO(Unit):
  IO.die(Unit, 2, "Usage: profile full|partial|reuse 1|2")

def select(full: Bool, partial: Bool, reuse: Bool, one: Bool, two: Bool) -> IO(Unit):
  match full partial reuse one two:
    case _ _ _ False{} False{}:
      usage()
    case False{} False{} False{} _ _:
      usage()
    case f p r a b:
      mode = Bool.pick(Mode, f, Full{}, Bool.pick(Mode, p, Partial{}, Reuse{}))
      run(S.pick(b, 2, 1), [mode], reports)

def args(xs: List<String>) -> IO(Unit):
  match xs:
    case _ <> +mode <> +scale <> Nil{}:
      select(String.eq(mode, "full"), String.eq(mode, "partial"), String.eq(mode, "reuse"),
        String.eq(scale, "1"), String.eq(scale, "2"))
    case _:
      usage()

def main() -> IO(Unit):
  do IO<Unit>:
    xs : List<String> <- IO.args()
    args(xs)
