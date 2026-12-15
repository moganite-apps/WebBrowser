# Exercise the same resize, input and submission loop as the app.
import Base
import ./Desktop.bend as D
import ./Input.bend as I
import ./Paint.bend as P
import ./PaintCheck.bend as Q
import ../redraw/Check.bend as C

def state(i: I.Input, want: U32, mode: Bool, exit: Bool) -> Bool:
  I.Input{y, m, q} = i
  U32.is_eq(F32.to_u32(F32.round(y)), want) && U32.is_eq(Bool.to_u32(m), Bool.to_u32(mode))
    && U32.is_eq(Bool.to_u32(q), Bool.to_u32(exit))

def controls() -> IO(Unit):
  +initial : I.Input = I.Input{0.0, False{}, False{}}
  +down : Event = Key{63233, True{}}
  +wheel : Event = Scroll{1.0, 1.0, 0.0, (0.0 - 3.0 : F32)}
  do IO<Unit>:
    C.assert(state(D.initial(2), 0, True{}, False{}) && state(D.initial(1), 0, False{}, False{}),
      "initial cache follows actual display scale")
    C.assert(state(I.apply([wheel, wheel, down, Key{99, True{}}], initial, 2.0, 560.0, 964.0),
      39, True{}, False{}), "fractional trackpad and mode switch")
    C.assert(state(I.apply([Key{63275, True{}}, Key{63276, True{}}, Close{}], initial, 2.0, 560.0, 964.0),
      452, False{}, True{}), "End, Page Up and Close")
    C.assert(state(I.apply([Key{32, True{}}, Key{63277, True{}}, Key{63273, True{}},
      Key{63232, True{}}, Key{27, True{}}], initial, 1.0, 560.0, 964.0), 0, False{}, True{}), "scroll bounds")
    C.assert(String.eq(D.resources("/a/Leitura.app/Contents/MacOS/Reader"), "/a/Leitura.app/Contents/Resources/"),
      "bundle resources")

type Step is Data:
  Step{w: U32, h: U32, top: U32, mode: Bool}

def steps(xs: List<&2, Step>, win: Window, +book: D.Book, +u: U32, last: P.Frame, old_h: U32, was: Bool) -> IO(Unit):
  match xs:
    case Nil{}:
      do IO<Unit>:
        Window.close(win)
        IO.print("PASS controls, idle, cache switch, scroll, narrow reflow and restore")
    case Step{+w, +h, +y, +mode} <> rest:
      +width = (w * u : U32)
      +height = (h * u : U32)
      do IO<Unit>:
        handle : Window <- Window.limits(win, w, h, w, h)
        size : Window & U32 & U32 <- Window.size(handle)
        D.present(size, book, u, last, old_h, was, I.Input{U32.to_f32(y), mode, False{}},
          next => +frame => +actual => +m => input => do IO<Unit>:
            C.assert(U32.is_eq(actual, height) && D.fits(Q.next(frame), width, u), "window size")
            C.assert(U32.is_eq(Bool.to_u32((Q.count(Q.next(frame)) > 0 : U32)), Bool.to_u32(mode)), "cache lifetime")
            C.assert(U32.is_zero(Q.diff(frame, P.draw(D.layout(book, width, u), False{}, height, y), width, height)), "returned pixels")
            steps(rest, next, book, u, frame, actual, m))

def start(pair: Window & U32, +book: D.Book) -> IO(Unit):
  (win, +u) = pair
  sheet = D.layout(book, (800 * u : U32), u)
  steps([Step{800,560,0,False{}}, Step{800,560,0,True{}}, Step{800,560,60,True{}},
    Step{800,560,60,True{}}, Step{371,413,60,True{}}, Step{371,413,910,True{}},
    Step{800,560,910,True{}}, Step{800,560,0,False{}}], win, book, u, P.Frame{sheet, 0, Pix{0}}, 0, False{})

def main() -> IO(Unit):
  do IO<Unit>:
    controls()
    book : D.Book <- D.load("")
    win : Window <- IO.try(Window, Window.open("Bend Browser   /   Reader check", 800, 560))
    pair : Window & U32 <- Window.scale(win, True{})
    start(pair, book)
