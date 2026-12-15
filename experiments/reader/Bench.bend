# Same document, glyphs, scroll events and native window for both modes.
# Time the first frame and warm-up separately. Print only after closing.
import Base
import ./Article.bend as A
import ./Flow.bend as L
import ./Paint.bend as P
import ./Input.bend as I
import ./Trace.bend as T
import ../redraw/Timing.bend as M
import ../redraw/WindowBench.bend as W
import ../redraw/Check.bend as C
import ../redraw/Profile.bend as R

def traces(n: Nat, xs: List<&2, M.Sample>) -> IO(Unit):
  match n xs:
    case _ Nil{}:
      IO.pure(Unit, Unit{})
    case 0n _:
      IO.die(Unit, 1, "Too many rows")
    case 1n+m row <> +rest:
      batch : List<&2, M.Sample> = row <> List.take(&2, M.Sample, rest, 31n)
      fields = List.foldr(~&2, ~M.Sample, ~List<&2, String>, ~(s => tail => R.raw(s) <> tail), batch, [])
      do IO<Unit>:
        IO.print(String.join(fields, " "))
        traces(m, List.drop(&2, M.Sample, rest, 31n))

def report(+mode: Bool, u: U32, startup: U32, wall: U32, +all: List<&2, M.Sample>) -> IO(Unit):
  +rows = List.drop(&2, M.Sample, all, 32n)
  +warm = List.take(&2, M.Sample, all, 32n)
  do IO<Unit>:
    workers : U32 <- IO.thread_count()
    C.assert(Nat.is_eq(List.length(&2, M.Sample, all), 128n) && U32.is_eq(M.wall(all), wall), "frame accounting")
    IO.print("run " ++ I.name(mode) ++ " " ++ U32.show(u) ++ " " ++ U32.show(workers) ++ " "
      ++ U32.show(startup) ++ " " ++ U32.show(M.wall(warm)) ++ " " ++ U32.show(M.wall(rows)))
    M.summary(rows)
    traces(4n, all)

def undisturbed(xs: List<Event>) -> Bool:
  match xs:
    case Nil{}:
      True{}
    case Close{} <> tail:
      False{}
    case Key{27, True{}} <> tail:
      False{}
    case Key{code, True{}} <> tail:
      (code >= 65536 : U32) && undisturbed(tail)
    case Scroll{x, y, dx, dy} <> tail:
      False{}
    case _ <> tail:
      undisturbed(tail)

def guard(ok: Bool, reason: String, win: Window, k: Window -> IO(Unit)) -> IO(Unit):
  match ok:
    case True{}:
      k(win)
    case False{}:
      do IO<Unit>:
        Window.close(win)
        IO.die(Unit, 1, reason)

def unpack(pair: Window & Image & List<Event>, k: Window -> IO(Unit)) -> IO(Unit):
  (win, image, events) = pair
  guard(undisturbed(events), "Stopped by keyboard, scroll or close event", win, k)

def submit(f: P.Frame, win: Window, requested: U32, start: Nat, before: Nat,
  done: Window -> P.Sheet -> Nat -> M.Sample -> IO(Unit)) -> IO(Unit):
  P.Frame{sheet, pos, image} = f
  do IO<Unit>:
    painted : Nat <- IO.now()
    shown : Window & Image & List<Event> <- Window.frame(win, image)
    presented : Nat <- IO.now()
    unpack(shown, w => guard(U32.is_eq(requested, pos), "Unexpected scroll position", w, handle => do IO<Unit>:
      +end : Nat <- IO.now()
      done(handle, sheet, end, M.split(start, before, painted, presented, end))))

def frame(pair: Window & U32 & U32, sheet: P.Sheet, +cache: Bool, +u: U32,
  last: U32, +target: U32, tick: Nat, done: Window -> P.Sheet -> Nat -> M.Sample -> IO(Unit)) -> IO(Unit):
  (win, w, h) = pair
  +y = U32.to_f32(last)
  +scale = U32.to_f32(u)
  dy = ((y - U32.to_f32(target)) * scale : F32)
  input = I.apply([Scroll{0.0, 0.0, 0.0, dy}], I.Input{y, cache, False{}}, scale, 560.0, 964.0)
  W.guard(U32.is_eq(w, (800 * u : U32)) && U32.is_eq(h, (560 * u : U32)), win, handle => do IO<Unit>:
    before : Nat <- IO.now()
    f : P.Frame <- IO.pure(P.Frame, P.draw(sheet, cache, (560 * u : U32), I.at(input)))
    submit(f, handle, target, tick, before, done))

def play(ys: List<&2, U32>, win: Window, sheet: P.Sheet, prev: U32, +mode: Bool, +u: U32,
  startup: U32, start: Nat, tick: Nat, rows: List<&2, M.Sample>) -> IO(Unit):
  match ys:
    case Nil{}:
      do IO<Unit>:
        Window.close(win)
        report(mode, u, startup, M.elapsed(tick, start), List.reverse(&2, M.Sample, rows))
    case +y <> rest:
      do IO<Unit>:
        dims : Window & U32 & U32 <- Window.size(win)
        frame(dims, sheet, mode, u, prev, y, tick, w => next => end => s =>
          play(rest, w, next, y, mode, u, startup, start, end, s <> rows))

def show(f: P.Frame, win: Window, mode: Bool, u: U32, start: Nat) -> IO(Unit):
  P.Frame{state, p, image} = f
  do IO<Unit>:
    out : Window & Image & List<Event> <- Window.frame(win, image)
    unpack(out, w => do IO<Unit>:
      +now : Nat <- IO.now()
      play(T.repeat(4n), w, state, 0, mode, u, M.elapsed(now, start), now, now, []))

def first(pair: Window & U32, +page: L.Page, want: U32, +mode: Bool, t0: Nat) -> IO(Unit):
  (win, +u) = pair
  guard(U32.is_eq(want, u) && U32.is_eq(L.bottom(page, 560), 964), "Unexpected scale or article height", win, w =>
    show(P.draw(P.fresh(page, (800 * u : U32), u), mode, (560 * u : U32), 0), w, mode, u, t0))

def run(+mode: Bool, +u: U32) -> IO(Unit):
  do IO<Unit>:
    start : Nat <- IO.now()
    blocks : List<&2, A.Block> <- A.load()
    fs : L.Fonts <- L.fonts()
    page : L.Page <- IO.pure(L.Page, L.page(blocks, fs, 800))
    win : Window <- IO.try(Window, Window.open("Bend Browser   /   Scroll test   ·   Esc to stop", 800, 560))
    scaled : Window & U32 <- Window.scale(win, U32.is_eq(u, 2))
    first(scaled, page, u, mode, start)

def args(xs: List<String>) -> IO(Unit):
  match xs:
    case _ <> "fresh" <> "1" <> Nil{}:
      run(False{}, 1)
    case _ <> "cache" <> "1" <> Nil{}:
      run(True{}, 1)
    case _ <> "fresh" <> "2" <> Nil{}:
      run(False{}, 2)
    case _ <> "cache" <> "2" <> Nil{}:
      run(True{}, 2)
    case _:
      IO.die(Unit, 2, "Usage: scroll-bench fresh|cache 1|2")

def main() -> IO(Unit):
  do IO<Unit>:
    list : List<String> <- IO.args()
    args(list)
