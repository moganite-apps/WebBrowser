# Path data for static SVG images. All coordinates are in user units.
# Limit the input and expansion before constructing the raster tree.
import Base

type Token is Data:
  Op{c: Char}
  Num{v: F32}

type Number is Data:
  Number{v: F32, tail: String}
  Bad{}

def value(valid: Bool, sign: F32, v: F32, tail: String) -> Number:
  match valid:
    case True{}: Number{(sign * v : F32),tail}
    case False{}: Bad{}

def part(s: String, whole: Bool) -> Bool:
  match s:
    case SCon{Chr{+c},rest}: ((c >= 48) && (c <= 57) : U32) || (whole && U32.is_eq(c,46))
    case _: False{}

# Exactly one recursive call per character, even under strict evaluation.
def digits(n: Nat, s: String, more: Bool, sign: F32, +v: F32, +place: F32, used: Bool) -> Number:
  match n s more:
    case _ tail False{}: value(used && (v <= 65536.0 : F32),sign,v,tail)
    case 1n+k SCon{Chr{+c},+rest} True{}:
      +dot = U32.is_eq(c,46)
      +d = U32.to_f32((c - 48 : U32))
      +whole = F32.is_eq(place,0.0)
      num = Bool.pick(F32,whole,(v * 10.0 + d : F32),(v + d * place : F32))
      next = Bool.pick(F32,dot,0.1,(place * 0.1 : F32))
      digits(k,rest,part(rest,whole && Bool.not(dot)),sign,Bool.pick(F32,dot,v,num),next,used || Bool.not(dot))
    case _ _ _: Bad{}

def unsigned(+s: String, sign: F32) -> Number:
  digits(24n,s,part(s,True{}),sign,0.0,0.0,False{})

def number(s: String) -> Number:
  match s:
    case SCon{'-',tail}: unsigned(tail,(0.0 - 1.0 : F32))
    case SCon{'+',tail}: unsigned(tail,1.0)
    case raw: unsigned(raw,1.0)

def token(c: Char, rest: String, result: Number) -> Token & String:
  match result:
    case Number{v,tail}: (Num{v},tail)
    case Bad{}: (Op{c},rest)

def next(s: String) -> Token & String:
  match s:
    case SCon{+c,+rest}: token(c,rest,number(SCon{c,rest}))
    case _: (Op{' '},"")

def push(t: Token, +acc: List<&2,Token>) -> List<&2,Token>:
  match t:
    case Op{+c}: Bool.pick(List<&2,Token>,Char.is_space(c) || Char.is_eq(c,','),acc,Op{c} <> acc)
    case x: x <> acc

def tokens(n: Nat, step: Token & String, acc: List<&2,Token>) -> List<&2,Token>:
  match n step:
    case _ Tuple{t,SNil{}}: List.reverse(&2,Token,push(t,acc))
    case 1n+k Tuple{t,rest}: tokens(k,next(rest),push(t,acc))
    case _ _: []

def scan(s: String) -> List<&2,Token>:
  tokens(768n,next(s),[])

type Edge is Data:
  Edge{x: F32, y: F32, end: F32, bottom: F32, direction: U32}

type Point is Data:
  Pt{x: F32, y: F32}

# Sort endpoints by y and retain winding. Horizontal edges have no crossing.
def line(a: Point, b: Point, +es: List<&2,Edge>) -> List<&2,Edge>:
  Pt{+x,+y} = a
  Pt{+u,+v} = b
  e : Edge = Bool.pick(Edge,(y < v : F32),Edge{x,y,u,v,1},Edge{u,v,x,y,4294967295})
  Bool.pick(List<&2,Edge>,F32.is_eq(y,v),es,e <> es)

def mid(a: Point, b: Point) -> Point:
  Pt{x,y} = a
  Pt{u,v} = b
  Pt{((x + u) * 0.5 : F32),((y + v) * 0.5 : F32)}

# Four subdivision levels give at most 16 straight segments per cubic.
def curve(n: Nat, +a: Point, +b: Point, +c: Point, +d: Point, es: List<&2,Edge>) -> List<&2,Edge>:
  match n:
    case 0n: line(a,d,es)
    case 1n++k:
      +p = mid(a,b)
      +q = mid(b,c)
      +r = mid(c,d)
      +u = mid(p,q)
      +v = mid(q,r)
      +m = mid(u,v)
      curve(k,m,v,r,d,curve(k,a,p,u,m,es))

def point(o: Point, dx: F32, dy: F32) -> Point:
  Pt{x,y} = o
  Pt{(x + dx : F32),(y + dy : F32)}

type Pen is Data:
  Pen{first: Point, current: Point, reflected: Point, edges: List<&2,Edge>}

type Step is Data:
  Step{pen: Pen, next: Char, tail: List<&2,Token>}
  Stop{}

# A smooth cubic reflects the preceding cubic's second control point.
# Other commands reset that control to the new current point.
def cubic(first: Point, +from: Point, one: Point, two: Point, +end: Point,
  es: List<&2,Edge>, op: Char, rest: List<&2,Token>) -> Step:
  Pt{+u,+v} = two
  Pt{+x,+y} = end
  reflected : Point = Pt{(x + x - u : F32),(y + y - v : F32)}
  Step{Pen{first,end,reflected,curve(4n,from,one,Pt{u,v},end,es)},op,rest}

def command(cmd: Char, op: Char, xs: List<&2,Token>, +a: Point, +b: Point, reflected: Point, +o: Point, es: List<&2,Edge>, rel: Bool) -> Step:
  match cmd xs:
    case 'z' rest: Step{Pen{a,a,a,line(b,a,es)},' ',rest}
    case 'm' Num{dx} <> Num{dy} <> rest:
      +p = point(o,dx,dy)
      Step{Pen{p,p,p,line(b,a,es)},Bool.pick(Char,rel,'l','L'),rest}
    case 'l' Num{dx} <> Num{dy} <> rest:
      +p = point(o,dx,dy)
      Step{Pen{a,p,p,line(b,p,es)},op,rest}
    case 'h' Num{dx} <> rest:
      Pt{x,y} = b
      Pt{ox,oy} = o
      +p : Point = Pt{(ox + dx : F32),y}
      Step{Pen{a,p,p,line(b,p,es)},op,rest}
    case 'v' Num{dy} <> rest:
      Pt{x,y} = b
      Pt{ox,oy} = o
      +p : Point = Pt{x,(oy + dy : F32)}
      Step{Pen{a,p,p,line(b,p,es)},op,rest}
    case 'c' Num{i} <> Num{j} <> Num{k} <> Num{l} <> Num{dx} <> Num{dy} <> rest:
      cubic(a,b,point(o,i,j),point(o,k,l),point(o,dx,dy),es,op,rest)
    case 's' Num{k} <> Num{l} <> Num{dx} <> Num{dy} <> rest:
      cubic(a,b,reflected,point(o,k,l),point(o,dx,dy),es,op,rest)
    case _ _: Stop{}

def draw(+op: Char, xs: List<&2,Token>, +pen: Pen) -> Step:
  Pen{a,+b,reflected,es} = pen
  +cmd = Char.to_lower(op)
  +rel = Char.is_eq(op,cmd)
  +o : Point = Bool.pick(Point,rel,b,Pt{0.0,0.0})
  command(cmd,op,xs,a,b,reflected,o,es,rel)

def walk(n: Nat, st: Step) -> Maybe<&2,List<&2,Edge>>:
  match n st:
    case _ Step{Pen{a,b,reflected,es},op,Nil{}}: Some{line(b,a,es)}
    case 1n+k Step{pen,prev,Op{op} <> rest}: walk(k,draw(op,rest,pen))
    case 1n+k Step{pen,prev,Num{x} <> rest}: walk(k,draw(prev,Num{x} <> rest,pen))
    case _ _: None{}

def path(xs: List<&2,Token>) -> Maybe<&2,List<&2,Edge>>:
  match xs:
    case Op{'M'} <> rest: walk(96n,draw('M',rest,Pen{Pt{0.0,0.0},Pt{0.0,0.0},Pt{0.0,0.0},[]}))
    case Op{'m'} <> rest: walk(96n,draw('m',rest,Pen{Pt{0.0,0.0},Pt{0.0,0.0},Pt{0.0,0.0},[]}))
    case _: None{}
