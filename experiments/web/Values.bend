# A length is a unit tag and a non-negative magnitude in hundredths.
# 0=px, 1=em, 2=rem, 3=%, 4=vh, 5=unitless line-height, 6=auto.
import Base
import ./Oklch.bend as O

def invalid() -> U32:
  4294967295

def clear() -> U32:
  16777216

def digit(+c: U32) -> U32:
  Bool.pick(U32,((c >= 48) && (c <= 57) : U32),(c - 48 : U32),
    Bool.pick(U32,((c >= 97) && (c <= 102) : U32),(c - 87 : U32),16))

def hex(s: String, +step: U32, n: U32, bad: Bool) -> U32:
  match s bad:
    case _ True{}: invalid()
    case SNil{} _: n
    case SCon{Chr{c},rest} _:
      +v = digit(c)
      hex(rest,step,(n * step + v * ((step - 1) / 15) : U32),(v > 15 : U32))

def channels(xs: List<&2,String>) -> U32:
  match xs:
    case r <> g <> b <> Nil{}:
      +a = Maybe.default(&2,U32,U32.read(String.trim(r)),256)
      +d = Maybe.default(&2,U32,U32.read(String.trim(g)),256)
      +c = Maybe.default(&2,U32,U32.read(String.trim(b)),256)
      Bool.pick(U32,((a < 256) && (d < 256) && (c < 256) : U32),(65536 * a + 256 * d + c : U32),invalid())
    case _: invalid()

def inside(s: String) -> String:
  String.reverse(String.drop(String.reverse(s),1n))

# Keep the functional parser out of the fallback arm for every
# character in the color names.
def named(s: String) -> U32:
  match s:
    case "black": 0
    case "silver": 12632256
    case "gray": 8421504
    case "grey": 8421504
    case "white": 16777215
    case "maroon": 8388608
    case "red": 16711680
    case "purple": 8388736
    case "fuchsia": 16711935
    case "green": 32768
    case "lime": 65280
    case "olive": 8421376
    case "yellow": 16776960
    case "navy": 128
    case "blue": 255
    case "teal": 32896
    case "aqua": 65535
    case "orange": 16753920
    case "rebeccapurple": 6697881
    case "transparent": 16777216
    case _: invalid()

def solid(s: String) -> U32:
  match s:
    case SCon{'#',+tail}:
      +n = String.length(tail)
      Bool.pick(U32,Nat.is_eq(n,3n) || Nat.is_eq(n,6n),hex(tail,Bool.pick(U32,Nat.is_eq(n,3n),256,16),0,False{}),invalid())
    case SCon{'r',SCon{'g',SCon{'b',SCon{'(',+tail}}}}:
      Bool.pick(U32,String.ends_with(tail,")"),channels(String.split(inside(tail),',')),invalid())
    case other: named(other)

def css_color(s: String) -> U32:
  match s:
    case SCon{'o',SCon{'k',SCon{'l',SCon{'c',SCon{'h',SCon{'(',+tail}}}}}}:
      Bool.pick(U32,String.ends_with(tail,")"),O.parse(inside(tail),invalid()),invalid())
    case other: solid(other)

def light(xs: List<&2,String>) -> U32:
  match xs:
    case a <> b <> Nil{}: solid(String.trim(a))
    case _: invalid()

def color(+s: String) -> U32:
  Bool.pick(U32,String.starts_with(s,"light-dark(") && String.ends_with(s,")"),
    light(String.split(inside(String.drop(s,11n)),',')),css_color(s))

def unit(s: String, +v: U32, line: Bool) -> U32:
  match s:
    case "px": v
    # 96 CSS px and 72 pt per inch. Keep hundredths until layout.
    case "pt": Bool.pick(U32,(v < 750000 : U32),((v * 4 + 1) / 3 : U32),invalid())
    case "em": (1000000 + v : U32)
    case "rem": (2000000 + v : U32)
    case "%": (3000000 + v : U32)
    case "vh": (4000000 + v : U32)
    case "": Bool.pick(U32,line,(5000000 + v : U32),Bool.pick(U32,U32.is_zero(v),0,invalid()))
    case _: invalid()

def decimal(s: String, +v: U32, +frac: U32, used: Bool, +line: Bool, bad: Bool) -> U32:
  match s frac bad:
    case _ _ True{}: invalid()
    case SCon{'.',tail} 100 False{}:
      decimal(tail,v,10,used,line,False{})
    case SCon{Chr{+c},+tail} f False{}:
      +d = digit(c)
      +whole = U32.is_eq(f,100)
      +next = Bool.pick(U32,whole,(v * 10 + d * 100 : U32),(v + d * f : U32))
      Bool.pick(U32,(d < 10 : U32),
        decimal(tail,next,Bool.pick(U32,whole,100,(f / 10 : U32)),True{},line,(next >= 1000000 : U32)),
        Bool.pick(U32,used,unit(SCon{Chr{c},tail},v,line),invalid()))
    case SNil{} _ False{}:
      Bool.pick(U32,used,unit("",v,line),invalid())

def length(s: String) -> U32:
  decimal(s,0,100,False{},False{},False{})

def resolve(tag: U32, +v: U32, +em: U32, part: U32, height: U32) -> U32:
  match tag:
    case 0: ((v + 50) / 100 : U32)
    case 1: ((v * em + 50) / 100 : U32)
    case 2: ((v * 16 + 50) / 100 : U32)
    case 3: ((v * part + 5000) / 10000 : U32)
    case 4: ((v * height + 5000) / 10000 : U32)
    case 5: ((v * em + 50) / 100 : U32)
    case _: 0

def pixels(+code: U32, +em: U32, part: U32, height: U32) -> U32:
  +v = (code % 1000000 : U32)
  tag = (code / 1000000 : U32)
  resolve(tag,v,em,part,height)
