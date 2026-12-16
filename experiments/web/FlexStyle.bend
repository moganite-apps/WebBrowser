# Formatting contexts travel through the worker protocol, with lengths
# still in CSS units. Resolve them against the new width on every reflow.
import Base
import ./Style.bend as S
import ./Cascade.bend as C
import ./Declarations.bend as D

# Ordinary groups keep their original wire format. Table groups carry a
# typed prefix, so a column span cannot be interpreted as a flex factor.
type Role is Data:
  Normal{}
  Table{spacing: U32}
  Row{}
  Cell{span: U32}

type Options is Data:
  Options{axis: U32, wrap: U32, justify: U32, align: U32, rows: U32, cols: U32,
    grow: U32, shrink: U32, basis: U32, self: U32, height: U32, border: U32, dx: U32, dy: U32, role: Role}

def defaults() -> Options:
  Options{0,0,0,0,0,0,0,100,6000000,4,6000000,0,0,0,Normal{}}

def opposite(+code: U32) -> U32:
  match code:
    case 6000000: 0
    case +v: Bool.pick(U32,(v >= 7000000 : U32),(v - 7000000 : U32),(v + 7000000 : U32))

def offset(rel: Bool, +near: U32, far: U32) -> U32:
  Bool.pick(U32,rel,Bool.pick(U32,U32.is_eq(near,6000000),opposite(far),near),0)

def encode(+p: List<&2,D.Prop>, flex: Bool, +rel: Bool) -> String:
  d = Bool.pick(U32,flex,C.get(p,"flex-direction",1),0)
  x = offset(rel,C.get(p,"left",6000000),C.get(p,"right",6000000))
  y = offset(rel,C.get(p,"top",6000000),C.get(p,"bottom",6000000))
  String.join([U32.show(d),U32.show(C.get(p,"flex-wrap",0)),U32.show(C.get(p,"justify-content",0)),
    U32.show(C.get(p,"align-items",0)),U32.show(C.get(p,"row-gap",0)),U32.show(C.get(p,"column-gap",0)),
    U32.show(C.get(p,"flex-grow",0)),U32.show(C.get(p,"flex-shrink",100)),U32.show(C.get(p,"flex-basis",6000000)),
    U32.show(C.get(p,"align-self",4)),U32.show(C.get(p,"height",6000000)),U32.show(C.get(p,"box-sizing",0)),
    U32.show(x),U32.show(y)],",")

def prepare(needed: Bool, p: List<&2,D.Prop>, flex: Bool, rel: Bool) -> String:
  match needed:
    case False{}: ""
    case True{}: encode(p,flex,rel)

def role(o: Options) -> Role:
  Options{d,w,j,a,r,c,g,s,b,v,h,z,x,y,k} = o
  k

def read(values: List<&2,U32>, role: Role) -> Maybe<&2,Options>:
  match values:
    case +d <> +w <> +j <> +a <> +r <> +c <> +g <> +s <> +b <> +v <> +h <> +z <> +x <> +y <> Nil{}:
      ok = ((d <= 4) && (w <= 1) && (j <= 6) && (a <= 3) && (r < 5000000) && (c < 5000000)
        && (g < 1000000) && (s < 1000000) && (b <= 6000000) && (v <= 4) && (h <= 6000000)
        && (z <= 1) && (x < 12000000) && (y < 12000000) : U32)
      Bool.pick(Maybe<&2,Options>,ok,Some{Options{d,w,j,a,r,c,g,s,b,v,h,z,x,y,role}},None{})
    case _: None{}

def fields(s: String, role: Role) -> Maybe<&2,Options>:
  read(S.decode(String.split(s,',')),role)

def tagged(xs: List<&2,String>, table: Bool) -> Maybe<&2,Options>:
  match xs table:
    case v <> tail <> Nil{} True{}:
      +gap = S.number(v)
      Bool.pick(Maybe<&2,Options>,(gap < 5000000 : U32),fields(tail,Table{gap}),None{})
    case v <> tail <> Nil{} False{}:
      +n = S.number(v)
      Bool.pick(Maybe<&2,Options>,((n > 0) && (n <= 32) : U32),fields(tail,Cell{n}),None{})
    case _ _: None{}

def decode(value: String) -> Maybe<&2,Options>:
  match value:
    case SCon{'T',s}: tagged(String.split(s,':'),True{})
    case SCon{'C',s}: tagged(String.split(s,':'),False{})
    case SCon{'R',SCon{':',s}}: fields(s,Row{})
    case s: fields(s,Normal{})

def parse(+value: String) -> Maybe<&2,Options>:
  Bool.pick(Maybe<&2,Options>,Nat.is_le(String.length(value),160n),decode(String.take(value,160n)),None{})
