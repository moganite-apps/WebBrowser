# Pair trials in one process. Measure cold line sets against identical input.
# Alternate which arm runs first. Pixel comparisons are outside the interval.
import Base
import ./Article.bend as A
import ./Flow.bend as L
import ./Paint.bend as P
import ./PaintCheck.bend as Q
import ../redraw/Check.bend as C
import ../redraw/Timing.bend as M

def compare(+a: P.Frame, +b: P.Frame, +keep: Bool) -> IO(Unit):
  do IO<Unit>:
    C.assert(U32.is_eq(Bool.to_u32(keep), Bool.to_u32((Q.count(Q.next(a)) > 0 : U32)))
      && U32.is_eq(Bool.to_u32(Bool.not(keep)), Bool.to_u32((Q.count(Q.next(b)) > 0 : U32))), "wrong cache state")
    C.assert(U32.is_zero(Q.diff(a, b, 1600, 1120)), "opening pixels differ")

def sample(label: String, +reverse: Bool, a: Nat, +b: Nat, c: Nat) -> IO(Unit):
  +x = M.elapsed(b,a)
  +y = M.elapsed(c,b)
  IO.print(label ++ " " ++ Bool.pick(String, reverse, "BA", "AB")
    ++ " " ++ U32.show(Bool.pick(U32, reverse, y, x)) ++ " " ++ U32.show(Bool.pick(U32, reverse, x, y)))

def paint(n: Nat, +s: P.Sheet, +reverse: Bool) -> IO(Unit):
  match n:
    case 0n:
      IO.pure(Unit, Unit{})
    case 1n+m:
      do IO<Unit>:
        a : Nat <- IO.now()
        left : P.Frame <- IO.pure(P.Frame, P.draw(s, reverse, 1120, 0))
        b : Nat <- IO.now()
        right : P.Frame <- IO.pure(P.Frame, P.draw(s, Bool.not(reverse), 1120, 0))
        c : Nat <- IO.now()
        compare(left, right, reverse)
        sample("paint", reverse, a,b,c)
        paint(m,s,Bool.not(reverse))

def fonts(parallel: Bool) -> IO(L.Fonts):
  match parallel:
    case True{}:
      L.parallel_fonts("../UniiBots/native/window/fonts/")
    case False{}:
      L.fonts()

def load(n: Nat, +bs: List<&2, A.Block>, +reverse: Bool) -> IO(Unit):
  match n:
    case 0n:
      IO.pure(Unit, Unit{})
    case 1n+m:
      do IO<Unit>:
        a : Nat <- IO.now()
        first : L.Fonts <- fonts(reverse)
        b : Nat <- IO.now()
        second : L.Fonts <- fonts(Bool.not(reverse))
        c : Nat <- IO.now()
        C.assert(U32.is_zero(Q.diff(P.draw(P.fresh(L.page(bs, first, 800), 1600, 2), False{},1120,0),
          P.draw(P.fresh(L.page(bs, second, 800), 1600, 2), False{},1120,0),1600,1120)), "font pixels differ")
        sample("fonts", reverse, a,b,c)
        load(m,bs,Bool.not(reverse))

def main() -> IO(Unit):
  do IO<Unit>:
    +bs : List<&2, A.Block> <- A.load()
    load(12n,bs,False{})
    fs : L.Fonts <- L.fonts()
    paint(48n,P.fresh(L.page(bs,fs,800),1600,2),False{})
