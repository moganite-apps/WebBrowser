import Base
import ./Scene.bend as S
import ./Paint.bend as P
import ./Trace.bend as T

# Count differing visible pixels, including a flat leaf opposite a subtree.
# Compare colours, never image identities, checksums or off-screen padding.
def area(+x: U32, +y: U32, +s: U32, +w: U32, +h: U32) -> U32:
  ((U32.min((x + s : U32), w) - U32.min(x, w)) * (U32.min((y + s : U32), h) - U32.min(y, h)) : U32)

def diff(+k: Nat, a: Image, b: Image, +x: U32, +y: U32, +w: U32, +h: U32) -> U32:
  match k a b:
    case n Pix{p} Pix{q}:
      S.pick(U32.is_eq(p, q), 0, area(x, y, U32.shln(1, n), w, h))
    case 0n _ _:
      1
    case 1n+e Qua{a0, a1, a2, a3} Qua{b0, b1, b2, b3}:
      +s = U32.shln(1, e)
      +xx = (x + s : U32)
      +yy = (y + s : U32)
      l m n r = diff(e, a0, b0, x, y, w, h) diff(e, a1, b1, xx, y, w, h)
        diff(e, a2, b2, x, yy, w, h) diff(e, a3, b3, xx, yy, w, h)
      (l + m + n + r : U32)

    case 1n+e Pix{+v} Qua{b0, b1, b2, b3}:
      +s = U32.shln(1, e)
      +xx = (x + s : U32)
      +yy = (y + s : U32)
      l m n r = diff(e, Pix{v}, b0, x, y, w, h) diff(e, Pix{v}, b1, xx, y, w, h)
        diff(e, Pix{v}, b2, x, yy, w, h) diff(e, Pix{v}, b3, xx, yy, w, h)
      (l + m + n + r : U32)

    case 1n+e Qua{a0, a1, a2, a3} Pix{+v}:
      +s = U32.shln(1, e)
      +xx = (x + s : U32)
      +yy = (y + s : U32)
      l m n r = diff(e, a0, Pix{v}, x, y, w, h) diff(e, a1, Pix{v}, xx, y, w, h)
        diff(e, a2, Pix{v}, x, yy, w, h) diff(e, a3, Pix{v}, xx, yy, w, h)
      (l + m + n + r : U32)

def compare(v: S.View, a: Image, b: Image) -> U32:
  S.View{+w, +h, u, p} = v
  diff(S.depth(S.View{w, h, u, p}), a, b, 0, 0, w, h)

def label(v: S.View) -> String:
  S.View{w, h, u, p} = v
  U32.show(w) ++ "x" ++ U32.show(h) ++ " " ++ U32.show(u) ++ "x pos=" ++ U32.show(p)

def assert(ok: Bool, why: String) -> IO(Unit):
  match ok:
    case True{}:
      IO.pure(Unit, Unit{})
    case False{}:
      IO.die(Unit, 1, "FAIL " ++ why)

def path(ps: List<&2, U32>, +u: U32, tail: List<&2, S.View>) -> List<&2, S.View>:
  match ps:
    case Nil{}:
      tail
    case p <> rest:
      T.base(u, p) <> path(rest, u, tail)

def odd(+u: U32, p: U32) -> S.View:
  S.view((517 * u : U32), (313 * u : U32), u, p)

def cases(+u: U32) -> List<&2, S.View>:
  path(T.path(), u,
    [T.first(u), odd(u, 606), odd(u, 84), odd(u, 1000), odd(u, 0),
     S.view((1025 * u : U32), (321 * u : U32), u, 0),
     S.view((1025 * u : U32), (321 * u : U32), u, 985),
     S.view((381 * u : U32), (581 * u : U32), u, 314),
     S.view((381 * u : U32), (581 * u : U32), u, 324), T.first(u)])

def pixels(v: S.View) -> Nat:
  S.View{w, h, u, p} = v
  U32.to_nat((w * h : U32))


def run(xs: List<&2, S.View>, old: Image, prev: S.View, +i: U32, total: Nat) -> IO(Unit):
  match xs:
    case Nil{}:
      IO.print("PASS " ++ label(prev) ++ " frames=" ++ U32.show(i) ++ " pixels="
        ++ Nat.show(total) ++ " different=0")
    case +next <> rest:
      do IO<Unit>:
        +im : Image <- IO.pure(Image, P.step(True{}, old, prev, next))
        +n : U32 <- IO.pure(U32, compare(next, P.full(next), im))
        assert(U32.is_zero(n), "step " ++ U32.show(i) ++ " " ++ label(next) ++ " different=" ++ U32.show(n))
        run(rest, im, next, (i + 1 : U32), Nat.add(total, pixels(next)))

def test(+u: U32) -> IO(Unit):
  run(cases(u), P.full(T.first(u)), T.first(u), 0, 0n)

def main() -> IO(Unit):
  +test_img : Image = Qua{Pix{4}, Pix{8}, Pix{4}, Pix{4}}
  +a = T.first(1)
  +b = T.base(1, 321)
  +changed = compare(b, P.full(a), P.full(b))
  do IO<Unit>:
    assert(U32.is_eq(diff(2n, test_img, Pix{4}, 0, 0, 3, 4), 2), "clipped leaf area")
    assert(U32.is_zero(diff(2n, Pix{4}, test_img, 0, 0, 2, 4)), "off-screen padding")
    assert((changed > 0 : U32), "stale frame accepted")
    IO.print("PASS stale frame rejected, different=" ++ U32.show(changed))
    test(1)
    test(2)
    run([T.first(2), T.base(2, 10), T.base(1, 10)], P.full(a), a, 0, 0n)
