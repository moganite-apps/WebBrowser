import Base
import ./GridTemplate.bend as G
import ./Values.bend as V

# Only typed, supported values enter the cascade. Expand shorthands before
# comparing importance and specificity against individual longhands.
type Prop is Data:
  Prop{key: String, value: U32, important: Bool}
  Columns{template: G.Template, important: Bool}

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
    case "block": 3
    case "inline": 4
    case "inline-block": 0
    case "flex": 2
    case "inline-flex": 2
    case "grid": 5
    case _: V.invalid()

def margin(+s: String) -> U32:
  Bool.pick(U32,String.eq(s,"auto"),6000000,V.length(s))

def direction(s: String) -> U32:
  match s:
    case "row": 1
    case "row-reverse": 2
    case "column": 3
    case "column-reverse": 4
    case _: V.invalid()

def place(s: String) -> U32:
  match s:
    case "normal": 0
    case "stretch": 0
    case "start": 1
    case "flex-start": 1
    case "center": 2
    case "end": 3
    case "flex-end": 3
    case _: V.invalid()

def justify(s: String) -> U32:
  match s:
    case "space-between": 4
    case "space-around": 5
    case "space-evenly": 6
    case other: place(other)

# Factors use hundredths, independently of length units.
def factor(s: String) -> U32:
  +v = V.decimal(s,0,100,False{},True{},False{})
  Bool.pick(U32,((v >= 5000000) && (v < 6000000) : U32),((v - 5000000) % 1000000 : U32),V.invalid())

def offset(s: String) -> U32:
  match s:
    case SCon{'-',tail}:
      +v = V.length(tail)
      Bool.pick(U32,(v < 5000000 : U32),(v + 7000000 : U32),V.invalid())
    case other: margin(other)

def value(k: String, +s: String) -> U32:
  match k:
    case "color": V.color(s)
    case "background-color": V.color(s)
    case "font-weight": weight(s)
    case "text-align": align(s)
    case "text-decoration": Bool.pick(U32,String.eq(s,"none"),0,Bool.pick(U32,String.eq(s,"underline"),1,V.invalid()))
    case "display": display(s)
    case "flex-direction": direction(s)
    case "flex-wrap": Bool.pick(U32,String.eq(s,"wrap"),1,Bool.pick(U32,String.eq(s,"nowrap"),0,V.invalid()))
    case "justify-content": justify(s)
    case "align-items": place(s)
    case "align-self": Bool.pick(U32,String.eq(s,"auto"),4,place(s))
    case "border-spacing":
      +v = V.length(s)
      Bool.pick(U32,U32.is_eq((v / 1000000 : U32),3),V.invalid(),v)
    case "border-collapse":
      Bool.pick(U32,String.eq(s,"collapse"),1,Bool.pick(U32,String.eq(s,"separate"),0,V.invalid()))
    case "row-gap": V.length(s)
    case "column-gap": V.length(s)
    case "flex-grow": factor(s)
    case "flex-shrink": factor(s)
    case "flex-basis": margin(s)
    case "position": Bool.pick(U32,String.eq(s,"relative"),1,Bool.pick(U32,String.eq(s,"static"),0,V.invalid()))
    case "left": offset(s)
    case "right": offset(s)
    case "top": offset(s)
    case "bottom": offset(s)
    case "height": margin(s)
    case "box-sizing": Bool.pick(U32,String.eq(s,"border-box"),1,Bool.pick(U32,String.eq(s,"content-box"),0,V.invalid()))
    case "font-size": V.length(s)
    case "line-height": Bool.pick(U32,String.eq(s,"normal"),5000120,V.decimal(s,0,100,False{},True{},False{}))
    case "max-width": V.length(s)
    case "width": margin(s)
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

def gaps(+a: U32, +b: U32, +i: Bool) -> List<&2,Prop>:
  bad = U32.is_eq(U32.max(a,b),V.invalid())
  Bool.pick(List<&2,Prop>,bad,[],[Prop{"row-gap",a,i},Prop{"column-gap",b,i}])

def gap(xs: List<&2,String>, i: Bool) -> List<&2,Prop>:
  match xs:
    case +a <> Nil{}: gaps(V.length(a),V.length(a),i)
    case a <> b <> Nil{}: gaps(V.length(a),V.length(b),i)
    case _: []

def triple(+g: U32, +s: U32, +b: U32, +i: Bool) -> List<&2,Prop>:
  bad = U32.is_eq(U32.max(g,U32.max(s,b)),V.invalid())
  Bool.pick(List<&2,Prop>,bad,[],[Prop{"flex-grow",g,i},Prop{"flex-shrink",s,i},Prop{"flex-basis",b,i}])

def flex(xs: List<&2,String>, i: Bool) -> List<&2,Prop>:
  match xs:
    case +a <> Nil{}:
      +none = String.eq(a,"none")
      +fixed = none || String.eq(a,"initial")
      +g = factor(a)
      +len = U32.is_eq(g,V.invalid())
      grow = Bool.pick(U32,fixed,0,Bool.pick(U32,len,100,g))
      basis = Bool.pick(U32,fixed,6000000,Bool.pick(U32,len,margin(a),0))
      triple(grow,Bool.pick(U32,none,0,100),basis,i)
    case a <> +b <> Nil{}:
      +s = factor(b)
      +len = U32.is_eq(s,V.invalid())
      triple(factor(a),Bool.pick(U32,len,100,s),Bool.pick(U32,len,margin(b),0),i)
    case a <> b <> c <> Nil{}: triple(factor(a),factor(b),margin(c),i)
    case _: []

def columns(template: Maybe<&2,G.Template>, i: Bool) -> List<&2,Prop>:
  match template:
    case Some{t}: [Columns{t,i}]
    case None{}: []

def grid(+s: String, i: Bool) -> List<&2,Prop>:
  rep = String.starts_with(s,"repeat(") && String.ends_with(s,")")
  columns(G.parse(rep,s,words(s)),i)

# Preserve the fallback key separately. Rebuilding a long name at
# every mismatching prefix makes the Bend checker expand each case.
def dispatch(key: String, original: String, s: String, i: Bool) -> List<&2,Prop>:
  match key:
    case "background": prop("background-color",s,i)
    case "margin": edges("margin",i,words(s))
    case "padding": edges("padding",i,words(s))
    case "gap": gap(words(s),i)
    case "grid-template-columns": grid(s,i)
    case "flex": flex(words(s),i)
    case "font": shorthand(words(s),i)
    case _: prop(original,s,i)

def property(+key: String, s: String, i: Bool) -> List<&2,Prop>:
  dispatch(key,key,s,i)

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
