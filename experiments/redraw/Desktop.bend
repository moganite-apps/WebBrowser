# Native window. Events and Window.size use physical pixels at either scale.
import Base
import ./Scene.bend as S
import ./Paint.bend as P

type Input is Data:
  Input{pos: U32, drag: Bool, partial: Bool, quit: Bool}

def initial() -> Input:
  Input{606, False{}, True{}, False{}}

def key(i: Input, code: U32) -> Input:
  Input{p, drag, mode, quit} = i
  match code:
    case 27:
      Input{p, drag, mode, True{}}
    case 32:
      Input{p, drag, Bool.not(mode), quit}
    case 63234:
      Input{(U32.max(10, p) - 10 : U32), drag, mode, quit}
    case 63235:
      Input{U32.min(1000, (p + 10 : U32)), drag, mode, quit}
    case 114:
      Input{606, False{}, mode, quit}
    case _:
      Input{p, drag, mode, quit}

def pointer(x: F32, w: U32) -> U32:
  F32.to_u32(F32.clamp((1000.0 * x / U32.to_f32(U32.max(w, 1)) : F32), 0.0, 1000.0))

def drag(on: Bool, x: F32, w: U32, i: Input) -> Input:
  match on i:
    case True{} Input{p, held, mode, q}:
      Input{pointer(x, w), held, mode, q}
    case False{} rest:
      rest

def event(e: Event, i: Input, w: U32) -> Input:
  match e i:
    case Close{} Input{p, d, m, q}:
      Input{p, False{}, m, True{}}
    case Key{code, True{}} state:
      key(state, code)
    case Press{0, tool, x, y, time, 0, down} Input{p, d, m, q}:
      Input{pointer(x, w), down, m, q}
    case Move{0, tool, x, y, time} Input{p, +d, m, q}:
      drag(d, x, w, Input{p, d, m, q})
    case Lost{0} Input{p, d, m, q}:
      Input{p, False{}, m, q}
    case Focus{False{}} Input{p, d, m, q}:
      Input{p, False{}, m, q}
    case _ state:
      state

def events(xs: List<Event>, i: Input, +w: U32) -> Input:
  match xs:
    case Nil{}:
      i
    case e <> tail:
      events(tail, event(e, i, w), w)

def title(part: Bool, u: U32) -> String:
  "Bend Browser   /   Sunset    ·    " ++ Bool.pick(String, part, "Partial", "Full") ++
    "    ·    " ++ U32.show(u) ++ "x    |    Drag or use arrows    ·    Space switches mode"

def retitle(change: Bool, w: Window, part: Bool, u: U32) -> IO(Window):
  match change:
    case False{}:
      IO.pure(Window, w)
    case True{}:
      Window.set_title(w, title(part, u))

def next_event(q: Window & Image & List<Event>, i: Input, width: U32,
  k: Window -> Image -> Input -> IO(Unit)) -> IO(Unit):
  (w, img, xs) = q
  k(w, img, events(xs, i, width))

# Both modes retain an unchanged frame. Frame submission still polls events.
def draw(idle: Bool, part: Bool, old: Image, prev: S.View, next: S.View) -> IO(Image):
  match idle:
    case True{}:
      do IO<Image>:
        IO.sleep(16)
        IO.pure(Image, old)
    case False{}:
      IO.pure(Image, P.step(part, old, prev, next))

def present(sized: Window & U32 & U32, +u: U32, i: Input, old: Image, +prev: S.View,
  was_partial: Bool, k: Window -> Image -> S.View -> Bool -> Input -> IO(Unit)) -> IO(Unit):
  (window, +w, h) = sized
  Input{+p, d, +part, q} = i
  +next = S.view(U32.max(1, w), U32.max(1, h), u, p)
  +change = Bool.not(U32.is_eq(Bool.to_u32(was_partial), Bool.to_u32(part)))
  idle = Bool.not(change) && P.same_size(prev, next) && P.same_pos(prev, next)
  do IO<Unit>:
    win : Window <- retitle(change, window, part, u)
    img : Image <- draw(idle, part, old, prev, next)
    frame : Window & Image & List<Event> <- Window.frame(win, img)
    next_event(frame, Input{p, d, part, q}, w, handle => out => st => k(handle, out, next, part, st))

def loop(fuel: Nat, window: Window, +u: U32, old: Image, prev: S.View, part: Bool, i: Input) -> IO(Unit):
  match fuel i:
    case 0n _:
      Window.close(window)
    case _ Input{p, d, m, True{}}:
      Window.close(window)
    case 1n+n state:
      do IO<Unit>:
        sized : Window & U32 & U32 <- Window.size(window)
        present(sized, u, state, old, prev, part, win => im => v => mode => ctrl =>
          loop(n, win, u, im, v, mode, ctrl))

def start(pair: Window & U32) -> IO(Unit):
  (window, +u) = pair
  do IO<Unit>:
    win : Window <- Window.set_title(window, title(True{}, u))
    loop(4294967295n, win, u, Pix{0}, S.View{0, 0, 0, 0}, True{}, initial())

def open() -> IO(Window):
  do IO<Window>:
    w : Window <- IO.try(Window, Window.open("Bend Browser", 800, 500))
    Window.limits(w, 320, 200, 1600, 1000)

def run(native: Bool) -> IO(Unit):
  do IO<Unit>:
    w : Window <- open()
    pair : Window & U32 <- Window.scale(w, native)
    start(pair)
