# macOS integration test. Drive the same size, paint and present path as
# the live app. The window is resized by its own limits and closed at the end.
import Base
import ./Scene.bend as S
import ./Paint.bend as P
import ./Desktop.bend as D
import ./Check.bend as C

def expect(i: D.Input, pos: U32, mode: Bool, stop: Bool) -> IO(Unit):
  D.Input{p, held, m, q} = i
  C.assert(U32.is_eq(p, pos) && Bool.not(held)
    && U32.is_eq(Bool.to_u32(m), Bool.to_u32(mode))
    && U32.is_eq(Bool.to_u32(q), Bool.to_u32(stop)), "input handling")

def input() -> IO(Unit):
  do IO<Unit>:
    expect(D.events([Press{0, Tool.Mouse{}, 50.0, 70.0, 1, 0, True{}},
      Move{0, Tool.Mouse{}, 400.0, 70.0, 2}, Focus{False{}},
      Move{0, Tool.Mouse{}, 440.0, 70.0, 3}], D.initial(), 1600), 250, True{}, False{})
    expect(D.events([Press{0, Tool.Mouse{}, 1000.0, 50.0, 1, 0, True{}},
      Press{0, Tool.Mouse{}, 1001.0, 50.0, 2, 0, False{}}, Key{63235, True{}},
      Key{63234, True{}}, Key{32, True{}}, Key{32, False{}}], D.initial(), 800), 990, False{}, False{})
    expect(D.events([Key{63234, True{}}, Key{114, True{}}, Key{27, True{}}], D.initial(), 800),
      606, True{}, True{})
    expect(D.events([Close{}], D.initial(), 800), 606, True{}, True{})
    IO.print("PASS drag, focus loss, arrows, reset, mode, escape and close")

type Step is Data:
  Step{width: U32, height: U32, native: Bool, pos: U32, partial: Bool}

def verify(win: Window, +im: Image, +got: S.View, +want: S.View, +mode: Bool,
  next: Window -> Image -> S.View -> Bool -> IO(Unit)) -> IO(Unit):
  do IO<Unit>:
    C.assert(P.same_size(got, want) && P.same_pos(got, want),
      "wanted " ++ C.label(want) ++ " got " ++ C.label(got))
    C.assert(U32.is_zero(C.compare(got, im, P.full(got))), "frame " ++ C.label(got))
    IO.print("PASS window " ++ C.label(got) ++ " partial=" ++ Bool.show(mode))
    IO.sleep(90)
    next(win, im, got, mode)

def show(scaled: Window & U32, step: Step, im: Image, prev: S.View, old_mode: Bool,
  next: Window -> Image -> S.View -> Bool -> IO(Unit)) -> IO(Unit):
  (win, +u) = scaled
  Step{w, h, native, +p, +part} = step
  want = S.view((w * u : U32), (h * u : U32), u, p)
  do IO<Unit>:
    C.assert(native || U32.is_eq(u, 1), "requested 1x")
    sized : Window & U32 & U32 <- Window.size(win)
    D.present(sized, u, D.Input{p, False{}, part, False{}}, im, prev, old_mode,
      handle => out => got => mode => ignored => verify(handle, out, got, want, mode, next))

def fit(win: Window, step: Step) -> IO(Window & U32):
  Step{+w, +h, native, p, part} = step
  do IO<Window & U32>:
    fixed : Window <- Window.limits(win, w, h, w, h)
    loose : Window <- Window.limits(fixed, 320, 200, 1600, 1000)
    Window.scale(loose, native)

def run(xs: List<&2, Step>, win: Window, im: Image, prev: S.View, part: Bool) -> IO(Unit):
  match xs:
    case Nil{}:
      Window.close(win)
    case +step <> rest:
      do IO<Unit>:
        pair : Window & U32 <- fit(win, step)
        show(pair, step, im, prev, part, handle => out => got => mode => run(rest, handle, out, got, mode))

def main() -> IO(Unit):
  do IO<Unit>:
    input()
    w : Window <- D.open()
    run([Step{800, 500, False{}, 606, True{}}, Step{800, 500, False{}, 323, True{}},
         Step{517, 313, False{}, 323, True{}}, Step{800, 500, True{}, 606, True{}},
         Step{800, 500, True{}, 313, True{}}, Step{613, 401, True{}, 313, False{}},
         Step{613, 401, True{}, 0, True{}}, Step{800, 500, False{}, 1000, True{}}],
      w, Pix{0}, S.View{0, 0, 0, 0}, True{})
