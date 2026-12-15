# Exercise the exact benchmark modes outside the timed window.
import Base
import ./Profile.bend as P
import ./Trace.bend as T
import ./Scene.bend as S
import ./Paint.bend as Paint
import ./Check.bend as C

def compare(ps: List<&2, U32>, +u: U32, +prev: S.View, full: Image, partial: Image, fixed: Image,
  +reference: Image) -> IO(Unit):
  match ps:
    case Nil{}:
      do IO<Unit>:
        C.assert(Paint.same_pos(prev, T.first(u)), "trace must close before the next block")
        IO.print("PASS full, partial and reuse over all 24 positions at " ++ U32.show(u) ++ "x")
    case +p <> rest:
      +a = P.target(P.Full{}, u, p)
      +b = P.target(P.Partial{}, u, p)
      +c = P.target(P.Reuse{}, u, p)
      +expected = T.base(u, p)
      do IO<Unit>:
        C.assert(Paint.same_pos(a, expected) && Paint.same_pos(b, expected)
          && Paint.same_pos(c, T.first(u)), "mode position")
        +f : Image <- P.paint(P.Full{}, full, prev, a)
        +d : Image <- P.paint(P.Partial{}, partial, prev, b)
        +r : Image <- P.paint(P.Reuse{}, fixed, T.first(u), c)
        C.assert(U32.is_zero(C.compare(expected, f, d)), "moving pixels " ++ C.label(expected))
        C.assert(U32.is_zero(C.compare(c, reference, r)), "reuse changed pixels")
        compare(rest, u, expected, f, d, r, reference)

def test(+u: U32) -> IO(Unit):
  +first = T.first(u)
  +image = Paint.full(first)
  compare(T.path(), u, first, image, image, image, image)

def main() -> IO(Unit):
  do IO<Unit>:
    test(1)
    test(2)
