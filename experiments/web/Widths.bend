# A page may have many media blocks for elements which it never uses.
# Only a rule whose rightmost selector can match can require a new width.
import Base
import ./Cascade.bend as C
import ./Media.bend as M
import ./Html.bend as H
import ./Declarations.bend as D
import element-html@0.1.0.2/dom.bend as Dom

def conditional(rs: List<&2,C.Rule>) -> Bool:
  match rs:
    case Nil{}: False{}
    case C.Rule{p,k,d,M.Range{0,4294967295} <> Nil{}} <> tail: conditional(tail)
    case _: True{}

def nodes(fuel: Nat, xs: List<&2,Dom.Node>, out: List<&2,C.Node>) -> List<&2,C.Node>:
  match fuel xs:
    case _ Nil{}: out
    case 0n _: out
    case 1n+n Dom.TextNode{s,i} <> tail: nodes(n,tail,out)
    case 1n+n Dom.Element{tag,+attrs,children} <> tail:
      classes = D.words(C.scan(H.attr(attrs,"class"),False{},0,""))
      node : C.Node = C.Node{tag,H.attr(attrs,"id"),classes,True{}}
      nodes(n,List.append(&2,Dom.Node,children,tail),node <> out)

def possible(xs: List<&2,C.Node>, +p: C.Part) -> Bool:
  match xs:
    case Nil{}: False{}
    case n <> rest: C.fits(p,n) || possible(rest,p)

def insert(xs: List<&2,U32>, +v: U32) -> List<&2,U32>:
  match xs v:
    case +points 0: points
    case +points 4294967295: points
    case Nil{} n: [n]
    case +x <> +tail +n:
      +more = Bool.pick(List<&2,U32>,U32.is_eq(x,n),tail,insert(tail,n))
      Bool.pick(List<&2,U32>,(n < x : U32),n <> x <> tail,x <> more)

def limits(xs: List<&2,M.Range>, acc: List<&2,U32>) -> List<&2,U32>:
  match xs:
    case Nil{}: acc
    case M.Range{a,b} <> rest: limits(rest,insert(insert(acc,a),b))

type Plan is Data:
  Plan{steps: List<&2,U32>, rules: List<&2,C.Rule>}

# Drop a whole conditional rule if it would exceed the profile budget.
# A missing upper bound must never turn into an unconditional rule.
def plan(rs: List<&2,C.Rule>, +ns: List<&2,C.Node>, +points: List<&2,U32>, acc: List<&2,C.Rule>) -> Plan:
  match rs:
    case Nil{}: Plan{points,List.reverse(&2,C.Rule,acc)}
    case C.Rule{p,k,d,M.Range{0,4294967295} <> Nil{}} <> tail:
      plan(tail,ns,points,C.Rule{p,k,d,[M.all()]} <> acc)
    case C.Rule{+p <> ps,k,d,+ranges} <> tail:
      +next = limits(ranges,points)
      +ok = Nat.is_le(List.length(&2,U32,next),5n) && possible(ns,p)
      +out = acc
      plan(tail,ns,Bool.pick(List<&2,U32>,ok,next,points),
        Bool.pick(List<&2,C.Rule>,ok,C.Rule{p <> ps,k,d,ranges} <> out,out))
    case other <> tail: plan(tail,ns,points,acc)

# Only the corresponding row or an immediate neighbor of the first
# profile may be reused. An inserted or hidden row need not invalidate
# every later match. Always compare the full record including link IDs.
def neighbor(left: String, +value: String, right: List<&2,String>) -> String:
  match right:
    case next <> rest:
      fallback = Bool.pick(String,String.eq(value,next),">",value)
      Bool.pick(String,String.eq(value,left),"<",fallback)
    case Nil{}: Bool.pick(String,String.eq(value,left),"<",value)

def reference(same: Bool, left: String, value: String, right: List<&2,String>) -> String:
  match same:
    case True{}: "="
    case False{}: neighbor(left,value,right)

def delta(xs: List<&2,String>, base: List<&2,String>, left: String) -> List<&2,String>:
  match xs base:
    case Nil{} _: []
    case x <> rest Nil{}: neighbor(left,x,[]) <> rest
    case +x <> tail +old <> +more:
      reference(String.eq(x,old),left,x,more) <> delta(tail,more,old)

def same(rs: List<&2,C.Rule>, +a: U32, +b: U32) -> Bool:
  match rs:
    case Nil{}: True{}
    case C.Rule{p,k,d,M.Range{0,4294967295} <> Nil{}} <> tail: same(tail,a,b)
    case C.Rule{p,k,d,+ranges} <> tail:
      x = M.matches(ranges,a)
      y = M.matches(ranges,b)
      U32.is_eq(Bool.to_u32(x),Bool.to_u32(y)) && same(tail,a,b)

def identical(xs: List<&2,String>, ys: List<&2,String>) -> Bool:
  match xs ys:
    case Nil{} Nil{}: True{}
    case a <> tail b <> more: String.eq(a,b) && identical(tail,more)
    case _ _: False{}

def encode(w: U32, rows: List<&2,String>, base: List<&2,String>) -> List<&2,String>:
  match rows:
    case css <> rest: ("W\t" ++ U32.show(w) ++ "\t" ++ css) <> delta(rest,List.drop(&2,String,base,1n),"")
    case _: []

def changed(identical: Bool, reuse: Bool, w: U32, rows: List<&2,String>, first: List<&2,String>) -> List<&2,String>:
  match identical reuse:
    case True{} _: []
    case False{} True{}: ["R\t" ++ U32.show(w)]
    case False{} False{}: encode(w,rows,first)

def fits(xs: List<&2,String>, +room: U32) -> Bool:
  match xs:
    case Nil{}: True{}
    case row <> tail:
      +size = (1 + U32.from_nat(String.length(row)) : U32)
      (size <= room : U32) && fits(tail,(room - U32.min(room,size) : U32))

def unconditional(rs: List<&2,C.Rule>) -> List<&2,C.Rule>:
  match rs:
    case Nil{}: []
    case C.Rule{p,k,d,M.Range{0,4294967295} <> Nil{}} <> tail:
      C.Rule{p,k,d,[M.all()]} <> unconditional(tail)
    case r <> tail: unconditional(tail)
