# One bounded table per adaptive reply. The worker compares computed
# styles before formatting them. References never cross document boundaries.
import Base
import ./Style.bend as S

# A small list keeps lookup bounded and leaves uncommon styles literal.
def capacity() -> U32:
  48

type Entry is Data:
  Entry{style: S.Style, key: String}

type Pool is Data:
  Off{}
  Pool{count: U32, entries: List<&2,Entry>}

type Code is Data:
  Code{key: String, pool: Pool}

def key(c: Code) -> String:
  Code{k,p} = c
  k

def updated(c: Code) -> Pool:
  Code{k,p} = c
  p

def equal(x: S.Style, y: S.Style) -> Bool:
  S.Style{a0,a1,a2,a3,a4,a5,a6,a7,a8,a9,a10,a11,a12,a13,a14,a15,a16,a17} = x
  S.Style{b0,b1,b2,b3,b4,b5,b6,b7,b8,b9,b10,b11,b12,b13,b14,b15,b16,b17} = y
  U32.is_eq(a0,b0) && U32.is_eq(a1,b1) && U32.is_eq(a2,b2) &&
    U32.is_eq(a3,b3) && U32.is_eq(a4,b4) && U32.is_eq(a5,b5) &&
    U32.is_eq(a6,b6) && U32.is_eq(a7,b7) && U32.is_eq(a8,b8) &&
    U32.is_eq(a9,b9) && U32.is_eq(a10,b10) && U32.is_eq(a11,b11) &&
    U32.is_eq(a12,b12) && U32.is_eq(a13,b13) && U32.is_eq(a14,b14) &&
    U32.is_eq(a15,b15) && U32.is_eq(a16,b16) && U32.is_eq(a17,b17)

def find(xs: List<&2,Entry>, hit: Bool, +s: S.Style, key: String) -> Maybe<&2,String>:
  match xs hit:
    case _ True{}: Some{key}
    case Nil{} False{}: None{}
    case Entry{value,k} <> tail False{}: find(tail,equal(s,value),s,k)

def add(hit: Maybe<&2,String>, full: Bool, +n: U32, xs: List<&2,Entry>, s: S.Style) -> Code:
  match hit full:
    case Some{k} _: Code{k,Pool{n,xs}}
    case None{} True{}: Code{S.show(s),Pool{n,xs}}
    case None{} False{}:
      +key = "@" ++ U32.show(n)
      Code{key,Pool{(n + 1 : U32),Entry{s,key} <> xs}}

def intern(pool: Pool, +s: S.Style) -> Code:
  match pool:
    case Off{}: Code{S.show(s),Off{}}
    case Pool{+n,+xs}: add(find(xs,False{},s,""),(n >= capacity() : U32),n,xs,s)

def headers(xs: List<&2,Entry>, acc: List<&2,String>) -> List<&2,String>:
  match xs:
    case Nil{}: acc
    case Entry{s,k} <> rest: headers(rest,("D\t" ++ S.show(s)) <> acc)

def table(p: Pool, rest: List<&2,String>) -> List<&2,String>:
  match p:
    case Off{}: rest
    case Pool{n,xs}: headers(xs,rest)

def lookup(xs: List<&2,S.Style>, n: U32) -> Maybe<&2,S.Style>:
  match xs n:
    case s <> rest 0: Some{s}
    case x <> rest i: lookup(rest,(i - 1 : U32))
    case Nil{} _: None{}

def read(xs: List<&2,S.Style>, key: String) -> Maybe<&2,S.Style>:
  match key:
    case SCon{'@',id}: lookup(xs,S.number(id))
    case css: S.read(css)
