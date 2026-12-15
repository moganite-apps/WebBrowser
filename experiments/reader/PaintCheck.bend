import Base
import ./Article.bend as A
import ./Flow.bend as L
import ./Paint.bend as P
import ./Trace.bend as T
import ../redraw/Check.bend as C

def count(s: P.Sheet) -> U32:
  P.Sheet{page, w, u, runs} = s
  U32.from_nat(List.length(&2, P.Run, runs))

def diff(a: P.Frame, b: P.Frame, +w: U32, +h: U32) -> U32:
  P.Frame{sa, ya, ia} = a
  P.Frame{sb, yb, ib} = b
  C.diff(6n+P.depth(w, h), ia, ib, 0, 0, w, h)

def next(f: P.Frame) -> P.Sheet:
  P.Frame{sheet, y, im} = f
  sheet

def offset(f: P.Frame) -> U32:
  P.Frame{sheet, y, im} = f
  y

def compare(path: List<&2, U32>, +reference: P.Sheet, state: P.Sheet, +w: U32, +h: U32,
  +max_y: U32, +bound: U32, peak: U32) -> IO(Unit):
  match path:
    case Nil{}:
      IO.print("PASS width_px=" ++ U32.show(w) ++ " height_px=" ++ U32.show(h)
        ++ " differing_pixels=0 peak_cached_lines=" ++ U32.show(peak))
    case +y <> rest:
      +baseline = P.draw(reference, False{}, h, y)
      +reuse = P.draw(state, True{}, h, y)
      +kept = count(next(reuse))
      do IO<Unit>:
        C.assert(U32.is_eq(offset(reuse), U32.min(max_y, y)) && U32.is_zero(count(next(baseline))), "scroll bounds or baseline retention")
        C.assert((kept <= bound : U32), "cache over viewport budget")
        C.assert(U32.is_zero(diff(baseline, reuse, w, h)), "visible difference at " ++ U32.show(y))
        compare(rest, reference, next(reuse), w, h, max_y, bound, U32.max(peak, kept))

def test(xs: List<&2, A.Block>, fs: L.Fonts, +width: U32, +height: U32, +u: U32, +path: List<&2, U32>) -> IO(Unit):
  +page = L.page(xs, fs, width)
  +w = (width * u : U32)
  +h = (height * u : U32)
  +sheet = P.fresh(page, w, u)
  do IO<Unit>:
    C.assert((diff(P.draw(sheet, False{}, h, 0), P.draw(sheet, False{}, h, 23), w, h) > 0 : U32), "stale frame went undetected")
    IO.print("frames=" ++ Nat.show(List.length(&2, U32, path)))
    compare(path, sheet, sheet, w, h, L.bottom(page, height), (height / 20 + 2 : U32), 0)

def main() -> IO(Unit):
  do IO<Unit>:
    +xs : List<&2, A.Block> <- A.load()
    +fs : L.Fonts <- L.fonts()
    test(xs, fs, 800, 560, 1, T.path())
    test(xs, fs, 800, 560, 2, T.path())
    test(xs, fs, 371, 413, 2, [0, 0, 41, 42, 61, 62, 73, 900, 99999, 99999, 0])
