# Compare every physical pixel against a coordinate-coded rectangle.
import Base
import ./Blit.bend as B
import ./Photo.bend as T

def pattern(n: Nat, +x: U32, +y: U32) -> Image:
  match n:
    case 0n: Pix{(1 + y * 32 + x : U32)}
    case 1n++m:
      +s = U32.shln(1,m)
      +r = (x + s : U32)
      +t = (y + s : U32)
      Qua{pattern(m,x,y),pattern(m,r,y),pattern(m,x,t),pattern(m,r,t)}

def child(img: Image, i: U32) -> Image:
  match img i:
    case Qua{a,b,c,d} 0: a
    case Qua{a,b,c,d} 1: b
    case Qua{a,b,c,d} 2: c
    case Qua{a,b,c,d} _: d
    case p _: p

def check(n: Nat, img: Image, +x: U32, +y: U32, +left: U32, +top: U32, +u: U32) -> Bool:
  match n img:
    case 0n Pix{rgb}:
      +i = (x / u : U32)
      +j = (y / u : U32)
      show = ((i >= left) && (j >= U32.max(top,12)) && (i < left + 23) && (j < top + 17) : U32)
      U32.is_eq(rgb,Bool.pick(U32,show,(1 + (j - top) * 32 + i - left : U32),0))
    case 0n _: False{}
    case 1n++m +src:
      +s = U32.shln(1,m)
      +r = (x + s : U32)
      +t = (y + s : U32)
      check(m,child(src,0),x,y,left,top,u) && check(m,child(src,1),r,y,left,top,u)
        && check(m,child(src,2),x,t,left,top,u) && check(m,child(src,3),r,t,left,top,u)

def frame(b: B.Bitmap, +u: U32, +n: Nat, +x: U32, +y: U32) -> Bool:
  B.Bitmap{src,px,py} = b
  box : B.Bounds = B.Bounds{(x * u : U32),(y * u : U32),((x + 23) * u : U32),((y + 17) * u : U32),
    (12 * u : U32),(512 * u : U32),src,(px * u : U32),(py * u : U32)}
  img = B.paint(n,2,B.quadrants(Pix{0}),box,0,0,U32.shln(1,n))
  check(n,img,0,0,x,y,u)

def offsets(n: Nat, +b: B.Bitmap) -> Bool:
  match n:
    case 0n: True{}
    case 1n++m:
      +y = (9 + U32.from_nat(m) : U32)
      frame(b,1,6n,3,y) && frame(b,2,7n,3,y) && frame(b,2,7n,4,y) && offsets(m,b)

def result(ok: Bool) -> IO(Unit):
  match ok:
    case True{}: IO.print("PASS all 16 scroll phases, 1x and 2x, clipping and reuse at a new x")
    case False{}: IO.die(Unit,1,"bitmap shift mismatch")

def main() -> IO(Unit):
  result(offsets(16n,B.prepare(T.Asset{"",23,17,0},3,5,pattern(5n,0,0))))
