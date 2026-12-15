# Compare the prepared reader to original TrueType rendering, including frame zero.
import Base
import ./Article.bend as A
import ./Flow.bend as L
import ./Paint.bend as P
import ./PaintCheck.bend as Q
import ./Trace.bend as T
import ../redraw/Check.bend as C

def check(+xs: List<&2, A.Block>, raw: L.Fonts, packed: L.Fonts, +width: U32, +height: U32,
  +u: U32, path: List<&2, U32>) -> IO(Unit):
  +a = L.page(xs, raw, width)
  +b = L.page(xs, packed, width)
  +w = (width * u : U32)
  +h = (height * u : U32)
  +end = L.bottom(a, height)
  do IO<Unit>:
    C.assert(U32.is_eq(end, L.bottom(b, height)), "article height changed")
    Q.compare(0 <> path, P.fresh(a,w,u), P.fresh(b,w,u), w,h,end,(height / 20 + 2 : U32),0)

def main() -> IO(Unit):
  do IO<Unit>:
    +xs : List<&2, A.Block> <- A.load()
    +raw : L.Fonts <- L.fonts()
    +packed : L.Fonts <- L.prepared("build/reader/")
    check(xs, raw, packed, 800, 560, 2, T.path())
    check(xs, raw, packed, 800, 560, 1, T.path())
    check(xs, raw, packed, 371, 413, 2, [1, 61, 62, 900, 99999, 99999, 0])
    fallback : L.Fonts <- L.available("build/reader/absent/", "../UniiBots/native/window/fonts/")
    check(xs, raw, fallback, 800, 560, 2, [1, 964, 0])
