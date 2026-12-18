import Base
import ./Background.bend as Bg
import ./Calc.bend as Math
import ./Variables.bend as X
import ./GridTemplate.bend as G
import ./Values.bend as V

# Defer whole-value references until selectors and inheritance are known.
# Expand shorthands in place so they retain their cascade position.
type Prop is Data:
  Prop{key: String, value: U32, important: Bool}
  Columns{template: G.Template, important: Bool}
  Define{binding: X.Binding, important: Bool}
  Use{key: String, expr: X.Expr, important: Bool}
  Backdrop{src: String, important: Bool}
  Formula{key: String, text: String, important: Bool}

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

# Color-only background shorthands reset an earlier image. An explicit
# background-color longhand leaves it intact.
def paint(+key: String, s: String, i: Bool) -> List<&2,Prop>:
  dispatch(key,key,s,i)

def image(src: Maybe<&2,String>, i: Bool) -> List<&2,Prop>:
  match src:
    case Some{path}: [Backdrop{path,i}]
    case _: []

def components(pair: U32 & U32, a: String, b: String, +i: Bool) -> List<&2,Prop>:
  (x,y) = pair
  +a0 = x
  +b0 = y
  ok = Bool.not(U32.is_eq(a0,V.invalid()) || U32.is_eq(b0,V.invalid()))
  Bool.pick(List<&2,Prop>,ok,[Prop{a,a0,i},Prop{b,b0,i}],[])

def position(xs: List<&2,String>, i: Bool) -> List<&2,Prop>:
  components(Bg.position(xs),"background-position-x","background-position-y",i)

def dimensions(xs: List<&2,String>, i: Bool) -> List<&2,Prop>:
  components(Bg.dimensions(xs),"background-width","background-height",i)

def reset_image(src: String, color: U32, +i: Bool) -> List<&2,Prop>:
  [Backdrop{src,i},Prop{"background-color",color,i},Prop{"background-position-x",0,i},
    Prop{"background-position-y",0,i},Prop{"background-width",6000000,i},Prop{"background-height",6000000,i}]

# A single URL, optional no-repeat and a position, optionally followed by
# a slash and a keyword or two dimensions. Reject partial multi-layer values.
def repeat_token(s: String) -> Bool:
  Bool.not(String.eq(String.to_lower(s),"no-repeat"))

def shorthand_parts(src: String, +p: List<&2,String>, size: List<&2,String>, +i: Bool) -> List<&2,Prop>:
  +a = position(Bool.pick(List<&2,String>,List.is_empty(&2,String,p),["left","top"],p),i)
  +b = dimensions(size,i)
  ok = Bool.not(List.is_empty(&2,Prop,a) || List.is_empty(&2,Prop,b))
  rest = List.append(&2,Prop,a,b)
  Bool.pick(List<&2,Prop>,ok,Backdrop{src,i} <> Prop{"background-color",V.clear(),i} <> rest,[])

def mixed(src: String, xs: List<&2,String>, i: Bool) -> List<&2,Prop>:
  match xs:
    case p <> Nil{}: shorthand_parts(src,words(p),["auto"],i)
    case p <> v <> Nil{}: shorthand_parts(src,words(p),words(v),i)
    case _: []

def shorthand_url(src: Maybe<&2,String>, xs: List<&2,String>, +i: Bool) -> List<&2,Prop>:
  match src:
    case Some{SCon{c,t}}:
      parts = List.filter(~String,~repeat_token,xs)
      mixed(SCon{c,t},String.split(String.to_lower(String.join(parts," ")),'/'),i)
    case _: []

def single_url(fuel: Nat, xs: List<&2,String>, +prefix: List<&2,String>, +i: Bool) -> List<&2,Prop>:
  match fuel xs:
    case 1n+n +word <> +rest:
      +src = Bg.read(word)
      match_url = Bool.not(Maybe.is_none(&2,String,src))
      Bool.pick(List<&2,Prop>,match_url,
        shorthand_url(src,List.append(&2,String,List.reverse(&2,String,prefix),rest),i),
        single_url(n,rest,word <> prefix,i))
    case _ _: []

def shorthand_image(src: Maybe<&2,String>, +s: String, +i: Bool) -> List<&2,Prop>:
  match src:
    case Some{path}: reset_image(path,V.clear(),i)
    case None{}:
      +rgb = V.color(String.to_lower(s))
      Bool.pick(List<&2,Prop>,U32.is_eq(rgb,V.invalid()),single_url(7n,words(s),[],i),reset_image("",rgb,i))

def property(key: String, +s: String, i: Bool) -> List<&2,Prop>:
  match key:
    case "background-image": image(Bg.read(s),i)
    case "background-position": position(words(String.to_lower(s)),i)
    case "background-size": dimensions(words(String.to_lower(s)),i)
    case "background": shorthand_image(Bg.read(s),s,i)
    case k: paint(k,String.to_lower(s),i)

# Evaluate constants once per rule. Only formulas with references need
# the matched element's environment. Preserve case in custom names.
def calculated(s: Maybe<&2,String>, k: String, i: Bool) -> List<&2,Prop>:
  match s:
    case Some{v}: property(k,v,i)
    case _: []

def formula(dynamic_value: Bool, +k: String, s: String, i: Bool) -> List<&2,Prop>:
  match dynamic_value:
    case True{}: [Formula{k,s,i}]
    case False{}: calculated(Math.read(s,k,[]),k,i)

def literal(math: Bool, k: String, +s: String, i: Bool) -> List<&2,Prop>:
  match math:
    case True{}: formula(String.contains(String.to_lower(s),"var("),k,s,i)
    case False{}: property(k,s,i)

def declaration(defines: Bool, uses: Bool, k: String, +s: String, i: Bool) -> List<&2,Prop>:
  match defines uses:
    case True{} _: [Define{X.Binding{k,X.definition(s)},i}]
    case _ True{}: [Use{String.to_lower(k),X.parse(5n,Some{s},True{}),i}]
    case _ _: literal(Math.starts(s),String.to_lower(k),s,i)

def read(+k: String, +s: String, i: Bool) -> List<&2,Prop>:
  declaration(X.custom(k),X.function(s),k,s,i)

def flags(k: String, xs: List<&2,String>) -> List<&2,Prop>:
  match xs:
    case s <> Nil{}: read(k,String.trim(s),False{})
    case s <> +bang <> Nil{}:
      Bool.pick(List<&2,Prop>,String.eq(String.to_lower(String.trim(bang)),"important"),read(k,String.trim(s),True{}),[])
    case _: []

def pair(xs: List<&2,String>) -> List<&2,Prop>:
  match xs:
    case k <> v <> Nil{}: flags(String.trim(k),String.split(v,'!'))
    case k <> v <> a <> rest: flags(String.trim(k),String.split(String.join(v <> a <> rest,":"),'!'))
    case _: []

def properties(xs: List<&2,String>, out: List<&2,Prop>) -> List<&2,Prop>:
  match xs:
    case Nil{}: out
    case s <> tail:
      properties(tail,List.append(&2,Prop,pair(String.split(s,':')),out))

def limited(s: String, limit: Nat) -> List<&2,Prop>:
  properties(List.take(&2,String,String.split(String.take(s,4096n),';'),limit),[])

def parse(s: String) -> List<&2,Prop>:
  limited(s,64n)

# Keep source order inside each priority and reuse the inherited list
# when there are no local definitions.
def dynamic(xs: List<&2,Prop>) -> Bool:
  match xs:
    case Nil{}: False{}
    case Define{v,i} <> tail: True{}
    case Use{k,e,i} <> tail: True{}
    case Formula{k,s,i} <> tail: True{}
    case p <> tail: dynamic(tail)

def definitions(xs: List<&2,Prop>, high: List<&2,X.Binding>, normal: List<&2,X.Binding>) -> List<&2,X.Binding>:
  match xs:
    case Nil{}: List.append(&2,X.Binding,List.reverse(&2,X.Binding,high),List.reverse(&2,X.Binding,normal))
    case Define{v,True{}} <> rest: definitions(rest,v <> high,normal)
    case Define{v,False{}} <> rest: definitions(rest,high,v <> normal)
    case p <> rest: definitions(rest,high,normal)

# Missing or mistyped substitutions mask earlier declarations. Propagate
# the normal default of each longhand instead of retrying the cascade.
def defaults(k: String, original: String, +i: Bool) -> List<&2,Prop>:
  match k:
    case "background": reset_image("",V.invalid(),i)
    case "background-position": position(["left","top"],i)
    case "background-size": dimensions(["auto"],i)
    case "background-image": [Backdrop{"",i}]
    case "margin": [Prop{"margin-top",V.invalid(),i},Prop{"margin-right",V.invalid(),i},
      Prop{"margin-bottom",V.invalid(),i},Prop{"margin-left",V.invalid(),i}]
    case "padding": [Prop{"padding-top",V.invalid(),i},Prop{"padding-right",V.invalid(),i},
      Prop{"padding-bottom",V.invalid(),i},Prop{"padding-left",V.invalid(),i}]
    case "gap": [Prop{"row-gap",V.invalid(),i},Prop{"column-gap",V.invalid(),i}]
    case "font": [Prop{"font-size",V.invalid(),i},Prop{"line-height",V.invalid(),i}]
    case "flex": [Prop{"flex-grow",V.invalid(),i},Prop{"flex-shrink",V.invalid(),i},Prop{"flex-basis",V.invalid(),i}]
    case "grid-template-columns": [Columns{G.single(),i}]
    case _: [Prop{original,V.invalid(),i}]

def reset(+k: String, i: Bool) -> List<&2,Prop>:
  defaults(k,k,i)

def checked(xs: List<&2,Prop>, k: String, i: Bool) -> List<&2,Prop>:
  match xs:
    case Nil{}: reset(k,i)
    case ps: ps

def substituted(math: Bool, +k: String, v: String, i: Bool) -> List<&2,Prop>:
  match math:
    case True{}: calculated(Math.read(v,k,[]),k,i)
    case False{}: property(k,v,i)

def typed(s: Maybe<&2,String>, +k: String, +i: Bool) -> List<&2,Prop>:
  match s:
    case None{}: reset(k,i)
    case Some{+v}: checked(substituted(Math.starts(v),k,v,i),k,i)

def resolve(xs: List<&2,Prop>, +env: List<&2,X.Binding>) -> List<&2,Prop>:
  match xs:
    case Nil{}: []
    case Define{v,i} <> rest: resolve(rest,env)
    case Formula{+k,s,+i} <> rest:
      ps = checked(calculated(Math.read(s,k,env),k,i),k,i)
      List.append(&2,Prop,ps,resolve(rest,env))
    case Use{k,expr,i} <> rest:
      ps = typed(X.substitute(expr,env,X.Missing{}),k,i)
      List.append(&2,Prop,ps,resolve(rest,env))
    case p <> rest: p <> resolve(rest,env)

type Computed is Data:
  Computed{props: List<&2,Prop>, env: List<&2,X.Binding>}

def compute(needed: Bool, +ps: List<&2,Prop>, parent: List<&2,X.Binding>) -> Computed:
  match needed:
    case False{}: Computed{ps,parent}
    case True{}:
      +env = X.extend(definitions(ps,[],[]),parent)
      Computed{resolve(ps,env),env}

def props(c: Computed) -> List<&2,Prop>:
  Computed{ps,env} = c
  ps

def environment(c: Computed) -> List<&2,X.Binding>:
  Computed{ps,env} = c
  env
