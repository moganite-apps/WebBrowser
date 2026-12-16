# Whole-value CSS variables. Only the style worker keeps these names.
import Base
import ./Values.bend as V

type Expr is Data:
  Literal{text: String}
  Reference{key: String, fallback: Expr}
  Missing{}
  Inherit{}

type Binding is Data:
  Binding{key: String, value: Expr}

def name_tail(s: String) -> Bool:
  match s:
    case SNil{}: True{}
    case SCon{+c,t}:
      Chr{v} = c
      (Char.is_alpha(c) || Char.is_digit(c) || Char.is_eq(c,'-') || Char.is_eq(c,'_') || (v >= 128 : U32))
        && name_tail(t)

def custom(s: String) -> Bool:
  match s:
    case SCon{'-',SCon{'-',+rest}}: Bool.not(String.is_empty(rest)) && name_tail(rest)
    case _: False{}

def function(s: String) -> Bool:
  match s:
    case SCon{a,SCon{b,SCon{c,SCon{'(',tail}}}}:
      Char.is_eq(Char.to_lower(a),'v') && Char.is_eq(Char.to_lower(b),'a') && Char.is_eq(Char.to_lower(c),'r')
    case _: False{}

type Call is Data:
  Call{key: String, rest: Maybe<&2,String>}

# Only the first comma separates arguments. An rgb() fallback has its own.
def arguments(s: String, rev: String) -> Call:
  match s:
    case SNil{}: Call{String.trim(String.reverse(rev)),None{}}
    case SCon{',',tail}: Call{String.trim(String.reverse(rev)),Some{String.trim(tail)}}
    case SCon{c,t}: arguments(t,SCon{c,rev})

def key_of(c: Call) -> String:
  Call{k,r} = c
  k

def rest_of(c: Call) -> Maybe<&2,String>:
  Call{k,r} = c
  r

def parse(fuel: Nat, s: Maybe<&2,String>, call: Bool) -> Expr:
  match fuel s call:
    case _ None{} _: Missing{}
    case _ Some{v} False{}: Literal{v}
    case 0n _ _: Missing{}
    case 1n+n Some{+v} True{}:
      +args = arguments(V.inside(String.drop(v,4n)),"")
      +key = key_of(args)
      +rest = rest_of(args)
      ok = custom(key) && String.ends_with(v,")")
      fallback = parse(n,rest,function(Maybe.default(&2,String,rest,"")))
      Bool.pick(Expr,ok,Reference{key,fallback},Missing{})

# An alias has a single dependency and an optional literal fallback.
# Consumers can chain fallbacks. Neither path builds an expanded string.
def definition(+s: String) -> Expr:
  +word = String.to_lower(s)
  +parent = String.eq(word,"inherit") || String.eq(word,"unset")
  Bool.pick(Expr,parent,Inherit{},Bool.pick(Expr,String.eq(word,"initial"),Missing{},parse(1n,Some{s},function(s))))

# Look up the first occurrence. An explicit missing value shadows ancestors.
def search(xs: List<&2,Binding>, +name: String, found: Maybe<&2,Expr>) -> Maybe<&2,Expr>:
  match xs found:
    case _ Some{v}: Some{v}
    case Nil{} _: None{}
    case Binding{k,v} <> rest _: search(rest,name,Bool.pick(Maybe<&2,Expr>,String.eq(k,name),Some{v},None{}))

def get(xs: List<&2,Binding>, name: String) -> Expr:
  Maybe.default(&2,Expr,search(xs,name,None{}),Missing{})

# A cycle invalidates every variable up to and including the repeated
# name. A caller outside that cycle may still supply its own fallback.
type Answer is Data:
  Answer{value: Expr, cycle: String}

def unwind(a: Answer, key: String, backup: Expr) -> Answer:
  match a:
    case Answer{Missing{},SNil{}}: Answer{backup,""}
    case Answer{Missing{},+loop}: Answer{Missing{},Bool.pick(String,String.eq(key,loop),"",loop)}
    case result: result

def local(v: Maybe<&2,Expr>, +parent: List<&2,Binding>, name: String) -> Expr:
  match v:
    case Some{Inherit{}}: get(parent,name)
    case Some{x}: x
    case None{}: get(parent,name)

def follow(fuel: Nat, +key: String, expr: Expr, +defs: List<&2,Binding>, +parent: List<&2,Binding>,
  +seen: List<&2,String>, repeated: Bool) -> Answer:
  match fuel expr repeated:
    case _ _ True{}: Answer{Missing{},key}
    case 0n _ _: Answer{Missing{},""}
    case 1n+n Reference{+name,backup} _:
      +path : List<&2,String> = key <> seen
      next = local(search(defs,name,None{}),parent,name)
      loop = List.contains(~String,~String.eq,path,name)
      unwind(follow(n,name,next,defs,parent,path,loop),key,backup)
    case _ v _: Answer{v,""}

def result(a: Answer) -> Expr:
  Answer{v,c} = a
  v

# Compute aliases on their declaring element. Changing --ink on a child
# cannot reinterpret a --title inherited from its parent. Literal values
# cost one pass, only references need to search the other definitions.
def compute(xs: List<&2,Binding>, +defs: List<&2,Binding>, +parent: List<&2,Binding>) -> List<&2,Binding>:
  match xs:
    case Nil{}: parent
    case Binding{+key,Inherit{}} <> rest:
      Binding{key,get(parent,key)} <> compute(rest,defs,parent)
    case Binding{+key,v} <> rest:
      value = result(follow(17n,key,v,defs,parent,[],False{}))
      Binding{key,value} <> compute(rest,defs,parent)

def extend(xs: List<&2,Binding>, parent: List<&2,Binding>) -> List<&2,Binding>:
  match xs:
    case Nil{}: parent
    case more:
      +defs = List.take(&2,Binding,more,96n)
      List.take(&2,Binding,compute(defs,defs,parent),128n)

def substitute(expr: Expr, +env: List<&2,Binding>, found: Expr) -> Maybe<&2,String>:
  match expr found:
    case _ Literal{s}: Some{s}
    case Literal{s} _: Some{s}
    case Reference{key,backup} _: substitute(backup,env,get(env,key))
    case _ _: None{}
