# Blit already decoded tiles in physical window coordinates. Y coordinates
# include the scroll offset to avoid unsigned subtraction above the viewport.
import Base
import ./Photo.bend as T
import ../navigation/Layout.bend as L

type Bounds is Data:
  Bounds{left: U32, top: U32, right: U32, bottom: U32, clip: U32, size: U32, src: Image, px: U32, py: U32}

def inside(b: Bounds, +x: U32, +y: U32, +s: U32) -> U32:
  Bounds{+left,+top,+right,+bottom,+clip,size,img,px,py} = b
  skip = ((x >= right) || (y >= bottom) || (x + s <= left) || (y + s <= U32.max(top,clip)) : U32)
  full = ((x >= left) && (y >= U32.max(top,clip)) && (x + s <= right) && (y + s <= bottom) : U32)
  +col = full && U32.is_zero(((x + px - left) % s : U32))
  row = U32.is_zero(((y + py - top) % s : U32))
  direct = Bool.pick(U32,row,1,Bool.pick(U32,(s <= 16 : U32),3,2))
  Bool.pick(U32,skip,0,Bool.pick(U32,col,direct,2))

def tile(n: Nat, src: Image, +size: U32, +x: U32, +y: U32, +want: U32, done: Bool) -> Image:
  match n src done:
    case 1n+m Qua{a,b,c,d} False{}:
      +s = (size / 2 : U32)
      +left = (x < s : U32)
      next = Bool.pick(Image,(y < s : U32),Bool.pick(Image,left,a,b),Bool.pick(Image,left,c,d))
      tile(m,next,s,(x % s : U32),(y % s : U32),want,U32.is_eq(s,want))
    case _ img _: img

def copy(b: Bounds, x: U32, y: U32, +s: U32) -> Image:
  Bounds{left,top,r,bot,clip,+size,src,px,py} = b
  tile(9n,src,size,(x + px - left : U32),(y + py - top : U32),s,U32.is_eq(size,s))

def quadrants(img: Image) -> Image:
  match img:
    case Pix{+rgb}: Qua{Pix{rgb},Pix{rgb},Pix{rgb},Pix{rgb}}
    case q: q

# A vertical scroll usually splits a tile across two cached rows. Stitch
# those two neighbours locally instead of walking from the root per pixel.
def rows(n: Nat, a: Image, b: Image, +delta: U32, +half: U32, center: Bool) -> Image:
  match n a b center:
    case _ Qua{p,q,r,s} Qua{t,u,v,w} True{}: Qua{r,s,t,u}
    case 1n++m Qua{p,q,+r,+s} Qua{+t,+u,v,w} False{}:
      +first = (delta < half : U32)
      +d = (delta % half : U32)
      +h = (half / 2 : U32)
      +mid = U32.is_eq(d,h)
      +l = rows(m,quadrants(r),quadrants(t),d,h,mid)
      +right = rows(m,quadrants(s),quadrants(u),d,h,mid)
      +left2 = rows(m,quadrants(Bool.pick(Image,first,p,t)),quadrants(Bool.pick(Image,first,r,v)),d,h,mid)
      +right2 = rows(m,quadrants(Bool.pick(Image,first,q,u)),quadrants(Bool.pick(Image,first,s,w)),d,h,mid)
      Bool.pick(Image,first,Qua{left2,right2,l,right},Qua{l,right,left2,right2})
    case _ img _ _: img

def shift(+b: Bounds, +x: U32, +y: U32, +s: U32) -> Image:
  Bounds{left,top,right,bottom,clip,size,src,px,py} = b
  +d = ((y + py - top) % s : U32)
  +h = (s / 2 : U32)
  a = copy(b,x,y,s)
  c = copy(b,x,(y + s : U32),s)
  rows(4n,quadrants(a),quadrants(c),d,h,U32.is_eq(d,h))

def prep(code: U32, img: Image) -> Image:
  match code:
    case 2: quadrants(img)
    case _: img

def paint(n: Nat, code: U32, img: Image, +b: Bounds, +x: U32, +y: U32, size: U32) -> Image:
  match n code img:
    case _ 1 _: copy(b,x,y,size)
    case _ 3 _: shift(b,x,y,size)
    case 1n++m 2 Qua{a,c,d,e}:
      +s = (size / 2 : U32)
      +r = (x + s : U32)
      +t = (y + s : U32)
      +aa = inside(b,x,y,s)
      +bb = inside(b,r,y,s)
      +cc = inside(b,x,t,s)
      +dd = inside(b,r,t,s)
      Qua{paint(m,aa,prep(aa,a),b,x,y,s),paint(m,bb,prep(bb,c),b,r,y,s),
        paint(m,cc,prep(cc,d),b,x,t,s),paint(m,dd,prep(dd,e),b,r,t,s)}
    case _ _ p: p

# Align the image to the document grid once in the worker. Only keep the
# aligned tree. The offset travels with the cached pixels, so another slot
# using the same URL and dimensions can still draw them at any position.
type Bitmap is Data:
  Bitmap{pixels: Image, px: U32, py: U32}

def prepare(+k: T.Asset, x: U32, y: U32, src: Image) -> Bitmap:
  w = T.width(k)
  h = T.height(k)
  bg = T.matte(k)
  +px = (x % 16 : U32)
  +py = ((L.bar() + y) % 16 : U32)
  b : Bounds = Bounds{px,py,(px + w : U32),(py + h : U32),0,U32.shln(1,T.side(k)),src,0,0}
  Bitmap{paint(9n,2,quadrants(Pix{bg}),b,0,0,512),px,py}
