# A small, local paint table for exported artwork. A fill can only refer
# to a preceding definition in this image. There is no URL loader here.
import Base
import element-html@0.1.0.2/dom.bend as D
import ./Values.bend as V
import ./SvgPath.bend as P
import ./SvgRaster.bend as R

type Rule is Data:
  Rule{name: String, fill: String, hidden: Bool}

type Paint is Data:
  Paint{ref: String, ink: R.Ink}

type Table is Data:
  Table{rules: List<&2,Rule>, paints: List<&2,Paint>}
  Invalid{}

def empty() -> Table:
  Table{[],[]}

def keys(xs: List<&2,D.Attr>, +allowed: List<&2,String>) -> Bool:
  match xs:
    case Nil{}: True{}
    case D.Attr{k,v} <> rest: List.contains(~String,~String.eq,allowed,k) && keys(rest,allowed)

def attr(xs: List<&2,D.Attr>, name: String) -> String:
  String.trim(D.attr_go(xs,name,""))

def fields(xs: List<&2,String>, +fill: String, +hide: Bool) -> Maybe<&2,Rule>:
  match xs:
    case Nil{}: Some{Rule{"",fill,hide}}
    case s <> rest:
      +v = String.trim(s)
      +color = String.starts_with(v,"fill:")
      ok = color || String.eq(v,"display:none") || String.eq(v,"display:inline") || String.is_empty(v)
      next = Bool.pick(String,color,String.trim(String.drop(v,5n)),fill)
      Bool.pick(Maybe<&2,Rule>,ok,fields(rest,next,hide || String.eq(v,"display:none")),None{})

def add(t: Table, name: String, item: Maybe<&2,Rule>) -> Table:
  match t name item:
    case Table{+rs,ps} SCon{'.',+key} Some{Rule{s,v,h}}:
      ok = Nat.is_le(List.length(&2,Rule,rs),31n) && Bool.not(String.is_empty(key))
      Bool.pick(Table,ok,Table{Rule{key,v,h} <> rs,ps},Invalid{})
    case _ _ _: Invalid{}

def rule(t: Table, pair: List<&2,String>) -> Table:
  match pair:
    case name <> body <> Nil{}: add(t,String.trim(name),fields(String.split(body,';'),"",False{}))
    case s <> Nil{}: Bool.pick(Table,String.is_empty(String.trim(s)),t,Invalid{})
    case _: Invalid{}

def rules(xs: List<&2,String>, t: Table) -> Table:
  match xs:
    case Nil{}: t
    case s <> rest: rules(rest,rule(t,String.split(s,'{')))

def sheet(+attrs: List<&2,D.Attr>, +raw: String, t: Table) -> Table:
  ok = keys(attrs,["type"]) && String.eq(D.attr_go(attrs,"type","text/css"),"text/css")
    && Nat.is_le(String.length(raw),2048n)
  Bool.pick(Table,ok,rules(String.split(raw,'}'),t),Invalid{})

def lookup(ps: List<&2,Paint>, +v: String) -> R.Ink:
  match ps:
    case Nil{}: R.Solid{V.invalid()}
    case Paint{id,ink} <> rest: Bool.pick(R.Ink,String.eq(v,id),ink,lookup(rest,v))

def solid(raw: String, inherited: R.Ink) -> R.Ink:
  match raw:
    case "": inherited
    case "inherit": inherited
    case "none": R.Solid{V.clear()}
    case "currentcolor": R.Solid{0}
    case text: R.Solid{V.solid(text)}

def brush(raw: String, ps: List<&2,Paint>, inherited: R.Ink) -> R.Ink:
  match raw:
    case SCon{'u',SCon{'r',SCon{'l',tail}}}: lookup(ps,tail)
    case v: solid(String.to_lower(v),inherited)

def find(rs: List<&2,Rule>, +name: String, +fallback: String) -> Rule:
  match rs:
    case Nil{}: Rule{"",fallback,False{}}
    case Rule{key,+v,h} <> rest:
      first : Rule = Rule{"",Bool.pick(String,String.is_empty(v),fallback,v),h}
      Bool.pick(Rule,String.eq(name,key),first,find(rest,name,fallback))

def use(r: Rule, ps: List<&2,Paint>, old: R.Ink) -> R.Ink:
  match r old:
    case _ R.Hidden{}: R.Hidden{}
    case Rule{n,f,True{}} _: R.Hidden{}
    case Rule{n,v,_} ink: brush(v,ps,ink)

def fill(t: Table, +a: List<&2,D.Attr>, old: R.Ink) -> R.Ink:
  match t:
    case Table{rs,ps}: use(find(rs,attr(a,"class"),attr(a,"fill")),ps,old)
    case _: R.Solid{V.invalid()}

# Invert a scale/translation before projecting the sample onto the
# gradient axis. Negative scales mirror the ramp along with the artwork.
type Transform is Data:
  Scale{x: F32, y: F32, left: F32, top: F32}
  Bad{}

def matrix(xs: List<&2,P.Token>) -> Transform:
  match xs:
    case P.Num{+a} <> P.Num{b} <> P.Num{c} <> P.Num{+d} <> P.Num{e} <> P.Num{f} <> Nil{}:
      ok = F32.is_eq(b,0.0) && F32.is_eq(c,0.0) && Bool.not(F32.is_eq(a,0.0) || F32.is_eq(d,0.0))
      Bool.pick(Transform,ok,Scale{a,d,e,f},Bad{})
    case _: Bad{}

def transform(s: String) -> Transform:
  match s:
    case "": Scale{1.0,1.0,0.0,0.0}
    case +v:
      ok = String.starts_with(v,"matrix(") && String.ends_with(v,")")
      Bool.pick(Transform,ok,matrix(P.scan(V.inside(String.drop(v,7n)))),Bad{})

def stop(+a: List<&2,D.Attr>, pos: String) -> U32:
  +style = attr(a,"style")
  +css = String.starts_with(style,"stop-color:")
  raw = Bool.pick(String,css,String.drop(style,11n),attr(a,"stop-color"))
  ok = keys(a,["offset","style","stop-color"]) && String.eq(attr(a,"offset"),pos) && (css || String.is_empty(style))
  Bool.pick(U32,ok,V.solid(String.to_lower(String.trim(raw))),V.invalid())

def ramp(t: Table, +id: String, +a: U32, +b: U32, tr: Transform, view: R.View, axis: List<&2,P.Token>) -> Table:
  match t tr view axis:
    case Table{rs,+ps} Scale{+sx,+sy,l,u} R.View{x,y,+s,viewport} P.Num{+p} <> P.Num{+q} <> P.Num{r} <> P.Num{z} <> Nil{}:
      +dx = (r - p : F32)
      +dy = (z - q : F32)
      +len = (dx * dx + dy * dy : F32)
      ok = ((a < 16777216) && (b < 16777216) : U32) && (len > 0.000001 : F32)
        && Bool.not(String.is_empty(id)) && Nat.is_le(List.length(&2,Paint,ps),15n)
      +den = (s * F32.max(len,0.000001) : F32)
      ink : R.Ink = R.Ramp{a,b,(x + (p * sx + l) * s : F32),(y + (q * sy + u) * s : F32),
        (dx / (den * sx) : F32),(dy / (den * sy) : F32)}
      Bool.pick(Table,ok,Table{rs,Paint{"(#" ++ id ++ ")",ink} <> ps},Invalid{})
    case _ _ _ _: Invalid{}

def gradient(+a: List<&2,D.Attr>, first: List<&2,D.Attr>, last: List<&2,D.Attr>, view: R.View, t: Table) -> Table:
  ok = keys(a,["id","gradientUnits","gradientTransform","x1","y1","x2","y2"])
    && String.eq(attr(a,"gradientUnits"),"userSpaceOnUse")
  axis = P.scan(String.join([attr(a,"x1"),attr(a,"y1"),attr(a,"x2"),attr(a,"y2")]," "))
  value = ramp(t,attr(a,"id"),stop(first,"0"),stop(last,"1"),transform(attr(a,"gradientTransform")),view,axis)
  Bool.pick(Table,ok,value,Invalid{})
