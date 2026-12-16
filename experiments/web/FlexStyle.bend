# Formatting contexts travel through the worker protocol, with lengths
# still in CSS units. Resolve them against the new width on every reflow.
import Base
import ./Style.bend as S
import ./Cascade.bend as C
import ./Declarations.bend as D

type Options is Data:
  Options{axis: U32, wrap: U32, justify: U32, align: U32, rows: U32, cols: U32,
    grow: U32, shrink: U32, basis: U32, self: U32, height: U32, border: U32, dx: U32, dy: U32}

def defaults() -> Options:
  Options{0,0,0,0,0,0,0,100,6000000,4,6000000,0,0,0}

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

def read(values: List<&2,U32>) -> Maybe<&2,Options>:
  match values:
    case +d <> +w <> +j <> +a <> +r <> +c <> +g <> +s <> +b <> +v <> +h <> +z <> +x <> +y <> Nil{}:
      ok = ((d <= 4) && (w <= 1) && (j <= 6) && (a <= 3) && (r < 5000000) && (c < 5000000)
        && (g < 1000000) && (s < 1000000) && (b <= 6000000) && (v <= 4) && (h <= 6000000)
        && (z <= 1) && (x < 12000000) && (y < 12000000) : U32)
      Bool.pick(Maybe<&2,Options>,ok,Some{Options{d,w,j,a,r,c,g,s,b,v,h,z,x,y}},None{})
    case _: None{}

def parse(value: String) -> Maybe<&2,Options>:
  read(S.decode(String.split(String.take(value,144n),',')))
