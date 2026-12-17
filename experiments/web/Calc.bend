# CSS math for values that can use the existing single-unit style fields.
# Keep fractional and negative intermediates until the final declaration.
import Base
import ./Variables.bend as X
import ./Values.bend as V

def starts(s: String) -> Bool:
  match s:
    case SCon{a,SCon{b,SCon{c,SCon{d,SCon{'(',t}}}}}:
      Char.is_eq(Char.to_lower(a),'c') && Char.is_eq(Char.to_lower(b),'a')
        && Char.is_eq(Char.to_lower(c),'l') && Char.is_eq(Char.to_lower(d),'c')
    case _: False{}

type Quantity is Data:
  Amount{unit: String, value: F32}
  Invalid{}

def bounded(ok: Bool, unit: String, +v: F32) -> Quantity:
  safe = ((v >= 0.0 - 1000000.0) && (v <= 1000000.0) : F32)
  Bool.pick(Quantity,ok && safe,Amount{unit,v},Invalid{})

def unit(s: String, v: F32) -> Quantity:
  match s:
    case "": Amount{"",v}
    case "px": Amount{"px",v}
    case "pt": Amount{"px",(v * 4.0 / 3.0 : F32)}
    case "em": Amount{"em",v}
    case "rem": Amount{"rem",v}
    case "%": Amount{"%",v}
    case "vh": Amount{"vh",v}
    case _: Invalid{}

def numeric(digit: Bool, v: Maybe<&2,F32>, suffix: String) -> Quantity:
  match digit v:
    case True{} Some{+x}: Bool.pick(Quantity,(x <= 1000000.0 : F32),unit(String.to_lower(suffix),x),Invalid{})
    case _ _: Invalid{}

def digits(s: String, +rev: String, point: Bool, digit: Bool, suffix: Maybe<&2,Char>) -> Quantity:
  match s point suffix:
    case tail _ Some{c}: numeric(digit,F32.read(String.reverse(rev)),SCon{c,tail})
    case SCon{'.',rest} False{} _: digits(rest,SCon{'.',rev},True{},False{},None{})
    case SCon{+c,t} p _:
      +ok = Char.is_digit(c)
      digits(t,Bool.pick(String,ok,SCon{c,rev},rev),p,ok || digit,
        Bool.pick(Maybe<&2,Char>,ok,None{},Some{c}))
    case SNil{} _ _: numeric(digit,F32.read(String.reverse(rev)),"")

def negate(q: Quantity) -> Quantity:
  match q:
    case Amount{u,n}: Amount{u,(0.0 - n : F32)}
    case _: Invalid{}

def number(s: String) -> Quantity:
  match s:
    case SCon{'-',t}: negate(digits(t,"",False{},False{},None{}))
    case SCon{'+',t}: digits(t,"",False{},False{},None{})
    case t: digits(t,"",False{},False{},None{})

# A reference supplies one numeric token, never more expression text.
def small(ok: Bool, s: String) -> Quantity:
  match ok:
    case True{}: number(s)
    case False{}: Invalid{}

def token(s: Maybe<&2,String>) -> Quantity:
  match s:
    case Some{+t}: small(Nat.is_le(String.length(t),32n),t)
    case _: Invalid{}

def divide(zero: Bool, unit: String, a: F32, b: F32) -> Quantity:
  match zero:
    case True{}: Invalid{}
    case False{}: bounded(True{},unit,(a / b : F32))

def combine(op: Char, a: Quantity, b: Quantity) -> Quantity:
  match op a b:
    case '+' Amount{+u,x} Amount{v,y}: bounded(String.eq(u,v),u,(x + y : F32))
    case '-' Amount{+u,x} Amount{v,y}: bounded(String.eq(u,v),u,(x - y : F32))
    case '*' Amount{"",x} Amount{v,y}: bounded(True{},v,(x * y : F32))
    case '*' Amount{u,x} Amount{"",y}: bounded(True{},u,(x * y : F32))
    case '/' Amount{u,x} Amount{"",+y}: divide(F32.is_eq(y,0.0),u,x,y)
    case _ _ _: Invalid{}

# Split at the last outer + or -, otherwise the last outer * or /.
# Keep the reversed prefix so recording a split takes constant space.
type Split is Data:
  Atom{}
  Cut{op: Char, left: String, right: String}
  Bad{}

def space(s: String) -> Bool:
  match s:
    case SCon{c,t}: Char.is_space(c)
    case _: False{}

def product(op: Char, l: String, r: String, best: Split) -> Split:
  match best:
    case Cut{'+',a,b}: Cut{'+',a,b}
    case Cut{'-',a,b}: Cut{'-',a,b}
    case _: Cut{op,l,r}

def choose(+c: Char, +l: String, +r: String, +best: Split) -> Split:
  add = Char.is_eq(c,'+') || Char.is_eq(c,'-')
  mul = Char.is_eq(c,'*') || Char.is_eq(c,'/')
  Bool.pick(Split,add && space(l) && space(r),Cut{c,l,r},
    Bool.pick(Split,mul,product(c,l,r,best),best))

def split(s: String, depth: U32, +rev: String, best: Split) -> Split:
  match s depth:
    case SNil{} 0: best
    case SNil{} _: Bad{}
    case SCon{')',t} 0: Bad{}
    case SCon{'(',t} d: split(t,(d + 1 : U32),SCon{'(',rev},best)
    case SCon{')',t} d: split(t,(d - 1 : U32),SCon{')',rev},best)
    case SCon{+c,+t} 0: split(t,0,SCon{c,rev},choose(c,rev,t,best))
    case SCon{c,t} d: split(t,d,SCon{c,rev},best)

def group(s: String) -> Bool:
  match s:
    case SCon{'(',t}: True{}
    case _: False{}

type Plan is Data:
  Leaf{value: Quantity}
  Pair{op: Char, left: String, right: String}
  Group{body: String}

def atom(math: Bool, wrapped: Bool, ref: Bool, text: String, env: List<&2,X.Binding>) -> Plan:
  match math wrapped ref:
    case yes True{} _:
      Group{String.trim(V.inside(String.drop(text,Bool.pick(Nat,yes,5n,1n))))}
    case _ _ True{}: Leaf{token(X.substitute(X.parse(5n,Some{text},True{}),env,X.Missing{}))}
    case _ _ _: Leaf{token(Some{text})}

def plan(part: Split, +text: String, env: List<&2,X.Binding>) -> Plan:
  match part:
    case Bad{}: Leaf{Invalid{}}
    case Atom{}:
      +math = starts(text)
      atom(math,(math || group(text)) && String.ends_with(text,")"),X.function(text),text,env)
    case Cut{op,a,b}: Pair{op,String.trim(String.reverse(a)),String.trim(b)}

def next(+s: String, env: List<&2,X.Binding>) -> Plan:
  plan(split(s,0,"",Atom{}),s,env)

def evaluate(n: Nat, p: Plan, +env: List<&2,X.Binding>) -> Quantity:
  match n p:
    case 0n _: Invalid{}
    case _ Leaf{q}: q
    case 1n+m Group{s}: evaluate(m,next(s,env),env)
    case 1n++m Pair{op,l,r}:
      combine(op,evaluate(m,next(l,env),env),evaluate(m,next(r,env),env))

def parse(ok: Bool, s: String, +env: List<&2,X.Binding>) -> Quantity:
  match ok:
    case False{}: Invalid{}
    case True{}:
      inner = String.trim(V.inside(String.drop(s,5n)))
      evaluate(10n,next(inner,env),env)

# The style protocol carries hundredths. Preserve the existing units and
# let the declaration parser expand single-value shorthands as usual.
def format(+v: U32, suffix: String) -> String:
  +frac = (v % 100 : U32)
  U32.show((v / 100 : U32)) ++ "." ++ Bool.pick(String,(frac < 10 : U32),"0","") ++ U32.show(frac) ++ suffix

def output(q: Quantity, +key: String) -> Maybe<&2,String>:
  match q:
    case Invalid{}: None{}
    case Amount{+u,+x}:
      scalar = String.eq(key,"line-height") || String.eq(key,"flex-grow") || String.eq(key,"flex-shrink")
      offset = String.eq(key,"top") || String.eq(key,"right") || String.eq(key,"bottom") || String.eq(key,"left")
      neg = (x < 0.0 : F32)
      +signed = offset && neg
      value = Bool.pick(F32,signed,(0.0 - x : F32),F32.max(0.0,x))
      +v = F32.to_u32(F32.round((value * 100.0 : F32)))
      ok = (scalar || Bool.not(String.is_empty(u))) && (v < 1000000 : U32)
      Bool.pick(Maybe<&2,String>,ok,Some{Bool.pick(String,signed,"-","") ++ format(v,u)},None{})

def read(+s: String, k: String, env: List<&2,X.Binding>) -> Maybe<&2,String>:
  ok = Nat.is_le(String.length(s),192n) && starts(s) && String.ends_with(s,")")
  output(parse(ok,s,env),k)
