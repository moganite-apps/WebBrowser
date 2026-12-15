import Base
import ./Values.bend as V

# Only typed, supported values enter the cascade. Expand shorthands before
# comparing importance and specificity against individual longhands.
type Prop is Data:
  Prop{key: String, value: U32, important: Bool}

def token(s: String) -> Bool:
  Bool.not(String.is_empty(s))

def words(s: String) -> List<&2,String>:
  List.filter(~String,~token,String.split(String.trim(s),' '))

def weight(v: String) -> U32:
  match v:
    case "bold": 1
    case "normal": 0
    case s:
      +n = Maybe.default(&2,U32,U32.read(s),0)
      Bool.pick(U32,((n > 0) && (n <= 1000) : U32),Bool.to_u32((n >= 600 : U32)),V.invalid())

def align(s: String) -> U32:
  match s:
    case "left": 0
    case "start": 0
    case "center": 1
    case "right": 2
    case "end": 2
    case _: V.invalid()

def display(s: String) -> U32:
  match s:
    case "none": 1
    case "block": 0
    case "inline": 0
    case "inline-block": 0
    case "flex": 0
    case "grid": 0
    case _: V.invalid()

def margin(+s: String) -> U32:
  Bool.pick(U32,String.eq(s,"auto"),6000000,V.length(s))

def value(k: String, +s: String) -> U32:
  match k:
    case "color": V.color(s)
    case "background-color": V.color(s)
    case "font-weight": weight(s)
    case "text-align": align(s)
    case "text-decoration": Bool.pick(U32,String.eq(s,"none"),0,Bool.pick(U32,String.eq(s,"underline"),1,V.invalid()))
    case "display": display(s)
    case "font-size": V.length(s)
    case "line-height": Bool.pick(U32,String.eq(s,"normal"),5000120,V.decimal(s,0,100,False{},True{},False{}))
    case "max-width": V.length(s)
    case "width": V.length(s)
    case "margin-top": margin(s)
    case "margin-right": margin(s)
    case "margin-bottom": margin(s)
    case "margin-left": margin(s)
    case "padding-top": V.length(s)
    case "padding-right": V.length(s)
    case "padding-bottom": V.length(s)
    case "padding-left": V.length(s)
    case _: V.invalid()

def prop(+key: String, s: String, i: Bool) -> List<&2,Prop>:
  +v = value(key,s)
  Bool.pick(List<&2,Prop>,U32.is_eq(v,V.invalid()),[],[Prop{key,v,i}])

def four(+k: String, +i: Bool, t: String, r: String, b: String, l: String) -> List<&2,Prop>:
  +a = k ++ "-top"
  +d = k ++ "-right"
  +e = k ++ "-bottom"
  +f = k ++ "-left"
  +aa = value(a,t)
  +dd = value(d,r)
  +ee = value(e,b)
  +ff = value(f,l)
  bad = U32.is_eq(U32.max(U32.max(aa,dd),U32.max(ee,ff)),V.invalid())
  Bool.pick(List<&2,Prop>,bad,[],[Prop{a,aa,i},Prop{d,dd,i},Prop{e,ee,i},Prop{f,ff,i}])

def edges(k: String, i: Bool, xs: List<&2,String>) -> List<&2,Prop>:
  match xs:
    case +a <> Nil{}: four(k,i,a,a,a,a)
    case +a <> +b <> Nil{}: four(k,i,a,b,a,b)
    case a <> +b <> c <> Nil{}: four(k,i,a,b,c,b)
    case a <> b <> c <> d <> Nil{}: four(k,i,a,b,c,d)
    case _: []

def font(xs: List<&2,String>, +i: Bool) -> List<&2,Prop>:
  match xs:
    case size <> line <> Nil{}:
      List.append(&2,Prop,prop("font-size",size,i),prop("line-height",line,i))
    case size <> Nil{}: prop("font-size",size,i)
    case _: []

def shorthand(xs: List<&2,String>, i: Bool) -> List<&2,Prop>:
  match xs:
    case size <> family <> tail: font(String.split(size,'/'),i)
    case _: []

def property(key: String, s: String, i: Bool) -> List<&2,Prop>:
  match key:
    case "background": prop("background-color",s,i)
    case "margin": edges("margin",i,words(s))
    case "padding": edges("padding",i,words(s))
    case "font": shorthand(words(s),i)
    case k: prop(k,s,i)

def flags(k: String, xs: List<&2,String>) -> List<&2,Prop>:
  match xs:
    case s <> Nil{}: property(k,String.trim(s),False{})
    case s <> +bang <> Nil{}:
      Bool.pick(List<&2,Prop>,String.eq(String.trim(bang),"important"),property(k,String.trim(s),True{}),[])
    case _: []

def pair(xs: List<&2,String>) -> List<&2,Prop>:
  match xs:
    case k <> v <> Nil{}: flags(String.trim(k),String.split(v,'!'))
    case _: []

def properties(xs: List<&2,String>, out: List<&2,Prop>) -> List<&2,Prop>:
  match xs:
    case Nil{}: out
    case s <> tail:
      properties(tail,List.append(&2,Prop,pair(String.split(s,':')),out))

def parse(s: String) -> List<&2,Prop>:
  properties(List.take(&2,String,String.split(String.to_lower(String.take(s,4096n)),';'),64n),[])
