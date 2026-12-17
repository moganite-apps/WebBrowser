# A slot is in logical document coordinates. Sharing is by rendered size
# and background as well as URL, so a transparent icon keeps the right matte.
import Base
import ./Address.bend as A
import bend-kit-url@0.4.1.0/url.bend as U

type Asset is Data:
  Asset{url: String, width: U32, height: U32, bg: U32}

type Slot is Data:
  Slot{key: Asset, x: U32, y: U32}

def same(a: Asset, b: Asset) -> Bool:
  Asset{u,w,h,bg} = a
  Asset{v,x,y,c} = b
  U32.is_eq(w,x) && U32.is_eq(h,y) && U32.is_eq(bg,c) && String.eq(u,v)

def allowed(from: Maybe<&2,U.Abs>, to: Maybe<&2,U.Abs>) -> Bool:
  match from to:
    case Some{a} Some{b}: A.same_origin(a,b)
    case _ _: False{}

def local(origin: String, url: String) -> Bool:
  allowed(A.address(origin),A.address(url))

def valid(+w: U32, +h: U32) -> Bool:
  # A wide banner can use the same pixel budget as a 384 by 256 photo.
  # Leave at least 16 px for grid alignment in the 512 px transfer tree.
  ((w > 0) && (h > 0) && (w <= 496) && (h <= 256) && (w * h <= 98304) : U32)

def depth(n: Nat, +target: U32, +s: U32, +d: Nat) -> Nat:
  match n:
    case 0n: d
    case 1n+m:
      Bool.pick(Nat,(s >= target : U32),d,depth(m,target,(s * 2 : U32),1n+d))

def side(k: Asset) -> Nat:
  Asset{url,w,h,rgb} = k
  depth(9n,U32.max(w,h),1,0n)

def request(page: String, key: Asset) -> String:
  Asset{url,w,h,rgb} = key
  String.join([page,url,U32.show(w),U32.show(h),U32.show(rgb)],"\t")

# Both bitmap and vector workers fold uniform quadrants before transfer.
def join(a: Image, b: Image, c: Image, d: Image) -> Image:
  match a b c d:
    case Pix{+w} Pix{+x} Pix{+y} Pix{+z}:
      Bool.pick(Image,U32.is_eq(w,x) && U32.is_eq(w,y) && U32.is_eq(w,z),Pix{w},Qua{Pix{w},Pix{x},Pix{y},Pix{z}})
    case i j k l: Qua{i,j,k,l}

# Preorder tree. Dot splits a tile. Two non-control Unicode scalars carry
# the red channel and the remaining 16 bits. No bytes are executable input.
def pack(img: Image, tail: String) -> String:
  match img:
    case Pix{+c}: SCon{Chr{(256 + (c >> 16n) : U32)},SCon{Chr{(65536 + (c .&. 65535) : U32)},tail}}
    case Qua{a,b,c,d}: SCon{'.',pack(a,pack(b,pack(c,pack(d,tail))))}

type Part is Data:
  Part{tile: Image, rest: String}
  Invalid{}

def branch(a: Part, k: Image -> String -> Part) -> Part:
  match a:
    case Invalid{}: Invalid{}
    case Part{img,rest}: k(img,rest)

def read(n: Nat, s: String) -> Part:
  match n s:
    case 1n++m SCon{'.',rest}:
      branch(read(m,rest),a => r =>
      branch(read(m,r),b => u =>
      branch(read(m,u),c => v =>
      branch(read(m,v),d => tail => Part{Qua{a,b,c,d},tail}))))
    case _ SCon{Chr{+a},SCon{Chr{+b},tail}}:
      ok = ((a >= 256) && (a < 512) && (b >= 65536) && (b < 131072) : U32)
      Bool.pick(Part,ok,Part{Pix{((a - 256) * 65536 + b - 65536 : U32)},tail},Invalid{})
    case _ _: Invalid{}

def done(result: Part) -> Maybe<&2,Image>:
  match result:
    case Part{img,SNil{}}: Some{img}
    case _: None{}
