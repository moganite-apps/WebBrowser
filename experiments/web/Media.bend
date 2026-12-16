# Width predicates on integer CSS pixels. Ranges are [lo, hi).
import Base
import ./Values.bend as V
import ./Declarations.bend as D

type Range is Data:
  Range{lo: U32, hi: U32}

def all() -> Range:
  Range{0,4294967295}

def none() -> Range:
  Range{0,0}

def intersect(a: Range, b: Range) -> Range:
  Range{x,y} = a
  Range{u,v} = b
  Range{U32.max(x,u),U32.min(y,v)}

def keep(r: Range, +xs: List<&2,Range>) -> List<&2,Range>:
  Range{+lo,+hi} = r
  Bool.pick(List<&2,Range>,(lo < hi : U32),Range{lo,hi} <> xs,xs)

def within(xs: List<&2,Range>, +r: Range, acc: List<&2,Range>) -> List<&2,Range>:
  match xs:
    case Nil{}: acc
    case a <> rest: within(rest,r,keep(intersect(a,r),acc))

def cross(xs: List<&2,Range>, +ys: List<&2,Range>, acc: List<&2,Range>) -> List<&2,Range>:
  match xs:
    case Nil{}: List.take(&2,Range,acc,8n)
    case r <> rest: cross(rest,ys,within(ys,r,acc))

def matches(xs: List<&2,Range>, +w: U32) -> Bool:
  match xs:
    case Nil{}: False{}
    case Range{a,b} <> rest: ((w >= a) && (w < b) : U32) || matches(rest,w)

# em and rem in a query refer to the initial size, independent of body.
def unit(tag: U32, +v: U32) -> U32:
  match tag:
    case 0: v
    case 1: (16 * (v % 1000000) : U32)
    case 2: (16 * (v % 1000000) : U32)
    case _: V.invalid()

def length(+v: U32) -> U32:
  unit((v / 1000000 : U32),v)

# Comparisons use the first matching integer and the first integer above
# the bound. Keep string dispatch out of pattern expansion in the compiler.
def bound(+op: String, +v: U32) -> Range:
  +ceil = ((v + 99) / 100 : U32)
  +next = ((v / 100) + 1 : U32)
  upper = Bool.pick(Range,String.eq(op,"max-width"),Range{0,next},none())
  lower = Bool.pick(Range,String.eq(op,"min-width"),Range{ceil,4294967295},upper)
  range = Bool.pick(Range,String.eq(op,"width"),Range{ceil,next},lower)
  Bool.pick(Range,U32.is_eq(v,V.invalid()),none(),range)

def order(+a: String, +b: String, reverse: Bool, +equal: Bool) -> Range:
  +left = String.eq(a,"width")
  +right = String.eq(b,"width")
  +v = length(V.length(Bool.pick(String,left,b,a)))
  +ceil = ((v + 99) / 100 : U32)
  +next = ((v / 100) + 1 : U32)
  lower : Range = Range{Bool.pick(U32,equal,ceil,next),4294967295}
  upper : Range = Range{0,Bool.pick(U32,equal,next,ceil)}
  valid = (left || right) && Bool.not(U32.is_eq(v,V.invalid()))
  Bool.pick(Range,valid,Bool.pick(Range,Bool.pick(Bool,reverse,right,left),upper,lower),none())

def pair(a: String, b: String, reverse: Bool) -> Range:
  match b:
    case SCon{'=',t}: order(String.trim(a),String.trim(t),reverse,True{})
    case s: order(String.trim(a),String.trim(s),reverse,False{})

def comparison(xs: List<&2,String>, +reverse: Bool) -> Range:
  match xs:
    case a <> b <> Nil{}: pair(a,b,reverse)
    case a <> +b <> c <> Nil{}:
      +key = String.trim(b)
      mid = Bool.pick(String,String.starts_with(key,"="),String.trim(String.drop(key,1n)),key)
      Bool.pick(Range,String.eq(mid,"width"),intersect(pair(a,b,reverse),pair("width",c,reverse)),none())
    case _: none()

def feature(+s: String, fields: List<&2,String>) -> Range:
  match fields:
    case key <> value <> Nil{}: bound(String.trim(key),length(V.length(String.trim(value))))
    case token <> Nil{}:
      +rev = String.contains(s,">")
      comparison(String.split(s,Bool.pick(Char,rev,'>','<')),rev)
    case _: none()

def prefix(xs: List<&2,String>, first: Bool) -> Bool:
  +key = String.join(xs," ")
  initial = String.is_empty(key) || String.eq(key,"screen and") || String.eq(key,"all and")
    || String.eq(key,"only screen and") || String.eq(key,"only all and")
  Bool.pick(Bool,first,initial,String.eq(key,"and"))

def clause(xs: List<&2,String>, first: Bool) -> Range:
  match xs:
    case p <> +f <> Nil{}:
      Bool.pick(Range,prefix(D.words(p),first),feature(f,String.split(f,':')),none())
    case _: none()

def conjunction(xs: List<&2,String>, first: Bool, acc: Range) -> Range:
  match xs:
    case last <> Nil{}:
      Bool.pick(Range,String.is_empty(String.trim(last)) && Bool.not(first),acc,none())
    case s <> tail: conjunction(tail,False{},intersect(acc,clause(String.split(s,'('),first)))
    case _: none()

def query(+s: String) -> Range:
  +kind = String.join(D.words(s)," ")
  unconditional = String.eq(kind,"screen") || String.eq(kind,"all")
    || String.eq(kind,"only screen") || String.eq(kind,"only all")
  Bool.pick(Range,unconditional,all(),conjunction(String.split(s,')'),True{},all()))

def alternatives(xs: List<&2,String>, acc: List<&2,Range>) -> List<&2,Range>:
  match xs:
    case Nil{}: acc
    case s <> rest: alternatives(rest,keep(query(String.trim(s)),acc))

def parse(+s: String) -> List<&2,Range>:
  short = Nat.is_le(String.length(s),512n)
  xs = String.split(String.to_lower(String.take(s,512n)),',')
  Bool.pick(List<&2,Range>,short,alternatives(List.take(&2,String,xs,8n),[]),[])

def attr(s: String) -> List<&2,Range>:
  match s:
    case SNil{}: [all()]
    case text: parse(text)

def header(+s: String) -> List<&2,Range>:
  media = String.starts_with(s,"@media ") || String.starts_with(s,"@media(")
  Bool.pick(List<&2,Range>,media,parse(String.drop(s,6n)),[])
