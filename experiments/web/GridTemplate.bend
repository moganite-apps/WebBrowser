# Templates stay in CSS units between worker and window. A repeated
# minmax() track uses 1..32 copies, or a responsive count at reflow.
import Base
import ./Values.bend as V

type Template is Data:
  Repeated{count: U32, minimum: U32}
  Explicit{tracks: List<&2,U32>}

def fit() -> U32:
  33

def fill() -> U32:
  34

def single() -> Template:
  Repeated{1,0}

def repeated(+n: U32, +minimum: U32) -> Maybe<&2,Template>:
  ok = ((n > 0) && (n <= 34) && (minimum < 5000000) : U32)
  Bool.pick(Maybe<&2,Template>,ok,Some{Repeated{n,minimum}},None{})

# Track values below 5000000 are lengths. The unitless range holds
# fractions in hundredths. Bound their sum for integer apportionment.
def valid(xs: List<&2,U32>, left: U32) -> Bool:
  match xs left:
    case Nil{} _: True{}
    case _ 0: False{}
    case +v <> tail n:
      ((v < 5000000) || ((v > 5000000) && (v <= 5010000)) : U32) && valid(tail,(n - 1 : U32))

def explicit(+xs: List<&2,U32>) -> Maybe<&2,Template>:
  ok = Bool.not(List.is_empty(&2,U32,xs)) && valid(xs,8)
  Bool.pick(Maybe<&2,Template>,ok,Some{Explicit{xs}},None{})

def tracks(xs: List<&2,String>) -> List<&2,U32>:
  match xs:
    case Nil{}: []
    case +s <> rest:
      number = String.reverse(String.drop(String.reverse(s),2n))
      +fr = V.decimal(number,0,100,False{},True{},False{})
      fraction = Bool.pick(U32,(fr > 5000000 : U32),fr,V.invalid())
      Bool.pick(U32,String.ends_with(s,"fr"),fraction,V.length(s)) <> tracks(rest)

def count(s: String) -> U32:
  match s:
    case "auto-fit": fit()
    case "auto-fill": fill()
    case +v:
      +n = Maybe.default(&2,U32,U32.read(v),0)
      Bool.pick(U32,Nat.is_le(String.length(v),2n) && (n <= 32 : U32),n,0)

def repeat_parts(xs: List<&2,String>) -> Maybe<&2,Template>:
  match xs:
    case n <> unit <> Nil{}:
      +k = count(String.trim(n))
      repeated(Bool.pick(U32,String.eq(String.trim(unit),"1fr") && (k <= 32 : U32),k,0),0)
    case n <> a <> b <> Nil{}:
      +lo = String.trim(a)
      +hi = String.trim(b)
      ok = String.starts_with(lo,"minmax(") && String.ends_with(hi,")") && String.eq(String.trim(V.inside(hi)),"1fr")
      minimum = V.length(String.trim(String.drop(lo,7n)))
      repeated(Bool.pick(U32,ok,count(String.trim(n)),0),minimum)
    case _: None{}

def parse(repeat: Bool, s: String, words: List<&2,String>) -> Maybe<&2,Template>:
  match repeat s:
    case True{} v: repeat_parts(String.split(V.inside(String.drop(v,7n)),','))
    case False{} "none": Some{single()}
    case False{} _: explicit(tracks(words))

def suffix(xs: List<&2,U32>) -> String:
  match xs:
    case Nil{}: ""
    case v <> rest: "," ++ U32.show(v) ++ suffix(rest)

def encode(t: Template) -> String:
  match t:
    case Repeated{n,minimum}: "G" ++ U32.show(n) ++ "," ++ U32.show(minimum) ++ ":"
    case Explicit{xs}: "G0" ++ suffix(xs) ++ ":"

def decode(xs: List<&2,U32>) -> Maybe<&2,Template>:
  match xs:
    case 0 <> rest: explicit(rest)
    case n <> minimum <> Nil{}: repeated(n,minimum)
    case _: None{}
