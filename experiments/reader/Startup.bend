# A fresh process per trial. Keep the first scroll in the trace, with no warm-up.
import Base
import ./Article.bend as A
import ./Flow.bend as L
import ./Paint.bend as P
import ./Bench.bend as B
import ./Trace.bend as T
import ../redraw/Timing.bend as M
import ../redraw/Check.bend as C

type Times is Data:
  Times{start: Nat, html: Nat, fonts: Nat, layout: Nat, window: Nat, paint: Nat, end: Nat}

def span(b: Nat, a: Nat) -> String:
  " " ++ U32.show(M.elapsed(b, a))

def report(mode: String, t: Times, +scroll: U32, +rows: List<&2, M.Sample>) -> IO(Unit):
  Times{+a, +b, +c, +d, +e, +f, +g} = t
  do IO<Unit>:
    workers : U32 <- IO.thread_count()
    C.assert(Nat.is_eq(List.length(&2, M.Sample, rows), 32n) && U32.is_eq(M.wall(rows), scroll), "scroll accounting")
    IO.print(mode ++ " " ++ U32.show(workers) ++ span(g,a) ++ span(b,a) ++ span(c,b) ++ span(d,c)
      ++ span(e,d) ++ span(f,e) ++ span(g,f) ++ " " ++ U32.show(scroll))
    B.traces(1n, rows)

def scroll(ys: List<&2, U32>, window: Window, sheet: P.Sheet, prev: U32, +cache: Bool,
  label: String, times: Times, start: Nat, tick: Nat, rows: List<&2, M.Sample>) -> IO(Unit):
  match ys:
    case Nil{}:
      do IO<Unit>:
        Window.close(window)
        report(label, times, M.elapsed(tick, start), List.reverse(&2, M.Sample, rows))
    case +y <> rest:
      do IO<Unit>:
        size : Window & U32 & U32 <- Window.size(window)
        B.frame(size, sheet, cache, 2, prev, y, tick, w => out => end => s =>
          scroll(rest, w, out, y, cache, label, times, start, end, s <> rows))

def present(f: P.Frame, win: Window, cache: Bool, label: String, a: Nat, b: Nat, c: Nat,
  d: Nat, e: Nat) -> IO(Unit):
  P.Frame{sheet, offset, image} = f
  do IO<Unit>:
    painted : Nat <- IO.now()
    pair : Window & Image & List<Event> <- Window.frame(win, image)
    B.unpack(pair, w => do IO<Unit>:
      +now : Nat <- IO.now()
      scroll(T.path(), w, sheet, 0, cache, label, Times{a,b,c,d,e,painted,now}, now, now, []))

def first(pair: Window & U32, +page: L.Page, +cache: Bool, label: String,
  a: Nat, b: Nat, c: Nat, d: Nat) -> IO(Unit):
  (window, u) = pair
  B.guard(U32.is_eq(u, 2) && U32.is_eq(L.bottom(page, 560), 964), "Expected the 2x article", window, w =>
    do IO<Unit>:
      ready : Nat <- IO.now()
      frame : P.Frame <- IO.pure(P.Frame, P.draw(P.fresh(page, 1600, 2), cache, 1120, 0))
      present(frame, w, cache, label, a, b, c, d, ready))

def fonts(ready: Bool) -> IO(L.Fonts):
  match ready:
    case True{}:
      L.prepared("build/reader/")
    case False{}:
      L.fonts()

def run(cache: Bool, +label: String) -> IO(Unit):
  do IO<Unit>:
    a : Nat <- IO.now()
    blocks : List<&2, A.Block> <- A.load()
    b : Nat <- IO.now()
    fs : L.Fonts <- fonts(String.eq(label, "ready"))
    c : Nat <- IO.now()
    page : L.Page <- IO.pure(L.Page, L.page(blocks, fs, 800))
    d : Nat <- IO.now()
    win : Window <- IO.try(Window, Window.open("Bend Browser   /   Opening and first scroll", 800, 560))
    pair : Window & U32 <- Window.scale(win, True{})
    first(pair, page, cache, label, a, b, c, d)

def args(xs: List<String>) -> IO(Unit):
  match xs:
    case _ <> "fresh" <> Nil{}:
      run(False{}, "fresh")
    case _ <> "cache" <> Nil{}:
      run(True{}, "cache")
    case _ <> "ready" <> Nil{}:
      run(True{}, "ready")
    case _:
      IO.die(Unit, 2, "Usage: startup fresh|cache|ready")

def main() -> IO(Unit):
  do IO<Unit>:
    xs : List<String> <- IO.args()
    args(xs)
