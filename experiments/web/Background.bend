# A single, bounded CSS image URL. Keep the original path case and reject
# ambiguous input instead of letting punctuation leak into the row protocol.
import Base
import ./Values.bend as V
import ./Address.bend as A
import bend-kit-url@0.4.1.0/url.bend as U

def end_char(q: Char, rev: String) -> String:
  match rev:
    case SCon{c,rest}: Bool.pick(String,Char.is_eq(c,q),String.reverse(rest),"")
    case _: ""

def ends(q: Char, s: String) -> String:
  end_char(q,String.reverse(s))

def unquote(s: String) -> String:
  match s:
    case SCon{Chr{34},v}: ends(Chr{34},v)
    case SCon{Chr{39},v}: ends(Chr{39},v)
    case v: v

def path(+s: String) -> Maybe<&2,String>:
  ok = A.clean(s) && Bool.not(String.is_empty(s) || String.starts_with(s,"#")
    || String.contains(s,"(") || String.contains(s,")") || String.contains(s,"\"") || String.contains(s,"'"))
    && Nat.is_le(String.length(s),2048n)
  Bool.pick(Maybe<&2,String>,ok,Some{s},None{})

def function(prefix: String, +s: String) -> Maybe<&2,String>:
  match prefix:
    case "none": Bool.pick(Maybe<&2,String>,String.eq(String.to_lower(s),"none"),Some{""},None{})
    case "url(": path(unquote(String.trim(ends(')',String.drop(s,4n)))))
    case _: None{}

def read(+s: String) -> Maybe<&2,String>:
  function(String.to_lower(String.take(s,4n)),s)

# Bind relative paths to the final stylesheet URL, including after a
# redirect. Embedded sheets and inline declarations use the HTML base.
def target(base: U.Abs, dest: Maybe<&2,U.Abs>) -> String:
  match dest:
    case Some{+url}: Bool.pick(String,A.same_origin(base,url),A.show(url),"")
    case _: ""

def absolute(+base: U.Abs, s: String) -> String:
  match s:
    case SNil{}: ""
    case path: target(base,A.resolve(base,path))

type Box is Data:
  Box{url: String, width: U32, height: U32}
  Empty{}

def box(+url: String, +w: U32, +h: U32) -> Box:
  # The existing reader reserves static pictures from positive CSS pixels.
  ok = Bool.not(String.is_empty(url)) && ((w >= 100) && (w < 1000000) && (h >= 100) && (h < 1000000)
    && ((w >= 150) || (h >= 150)) : U32)
  Bool.pick(Box,ok,Box{url,V.pixels(w,0,0,0),V.pixels(h,0,0,0)},Empty{})

# The size is relative to the padding box. A position percentage uses
# the space left after sizing the picture, which can be negative.
type Layer is Data:
  Flat{}
  Layer{url: String, x: U32, y: U32, width: U32, height: U32}

def wire(l: Layer) -> String:
  match l:
    case Flat{}: ""
    case Layer{src,x,y,w,h}: "\t" ++ String.join([src,U32.show(x),U32.show(y),U32.show(w),U32.show(h)],"\t")

def active(l: Layer) -> Bool:
  match l:
    case Flat{}: False{}
    case _: True{}

def measure(s: String) -> U32:
  +n = V.length(s)
  Bool.pick(U32,(n < 4000000 : U32),n,V.invalid())

def axis(s: String, vertical: Bool) -> U32:
  match s:
    case "left": Bool.pick(U32,vertical,V.invalid(),0)
    case "top": Bool.pick(U32,vertical,0,V.invalid())
    case "center": 3005000
    case "right": Bool.pick(U32,vertical,V.invalid(),3010000)
    case "bottom": Bool.pick(U32,vertical,3010000,V.invalid())
    case SCon{'-',s}:
      +n = measure(s)
      Bool.pick(U32,(n < 4000000 : U32),(7000000 + n : U32),V.invalid())
    case v: measure(v)

def vertical(+s: String) -> Bool:
  String.eq(s,"top") || String.eq(s,"bottom")

def horizontal(+s: String) -> Bool:
  String.eq(s,"left") || String.eq(s,"right")

def position(xs: List<&2,String>) -> U32 & U32:
  match xs:
    case +a <> Nil{}:
      Bool.pick(U32 & U32,vertical(a),(3005000,axis(a,True{})),(axis(a,False{}),3005000))
    case +a <> +b <> Nil{}:
      flip = (vertical(a) && (horizontal(b) || String.eq(b,"center"))) || (String.eq(a,"center") && horizontal(b))
      Bool.pick(U32 & U32,flip,(axis(b,False{}),axis(a,True{})),(axis(a,False{}),axis(b,True{})))
    case _: (V.invalid(),V.invalid())

def extent(s: String) -> U32:
  match s:
    case "auto": 6000000
    case v: measure(v)

# Like auto, these are outside the length ranges. Keep the keyword
# atomic across both axes until the decoder knows the intrinsic ratio.
def cover() -> U32:
  6000001

def contain() -> U32:
  6000002

def fitted(+w: U32, +h: U32) -> Bool:
  U32.is_eq(w,h) && (U32.is_eq(w,cover()) || U32.is_eq(w,contain()))

def dimensions(xs: List<&2,String>) -> U32 & U32:
  match xs:
    case "cover" <> Nil{}: (cover(),cover())
    case "contain" <> Nil{}: (contain(),contain())
    case a <> b <> Nil{}: (extent(a),extent(b))
    case "auto" <> Nil{}: (6000000,6000000)
    case _: (V.invalid(),V.invalid())

def valid_axis(+n: U32) -> Bool:
  ((n < 4000000) || ((n >= 7000000) && (n < 11000000)) : U32)

def valid_size(+n: U32) -> Bool:
  (n < 4000000 : U32) || U32.is_eq(n,6000000)
