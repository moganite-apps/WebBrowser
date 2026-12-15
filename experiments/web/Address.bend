# Keep one spelling for the address bar, history, the GET and the link base.
import Base
import bend-kit-url@0.4.1.0/url.bend as U

def clean(s: String) -> Bool:
  match s:
    case SNil{}:
      True{}
    case SCon{Chr{+c},rest}:
      ((c > 32) && (c < 127) : U32) && Bool.not(U32.is_eq(c,92)) && clean(rest)

def host(s: String) -> Bool:
  match s:
    case SNil{}:
      True{}
    case SCon{+c,rest}:
      (Char.is_alpha(c) || Char.is_digit(c) || Char.is_eq(c,'.') || Char.is_eq(c,'-') || Char.is_eq(c,':')) && host(rest)

def same_origin(doc: U.Abs, dest: U.Abs) -> Bool:
  U.Abs{s,h,p,t} = doc
  U.Abs{a,b,c,d} = dest
  String.eq(s,a) && String.eq(String.to_lower(h),String.to_lower(b)) && U32.is_eq(p,c)

def show(+a: U.Abs) -> String:
  U.Abs{scheme,h,p,target} = a
  scheme ++ "://" ++ U.host_field(a) ++ target

def valid(a: Maybe<&2,U.Abs>) -> Maybe<&2,U.Abs>:
  match a:
    case None{}:
      None{}
    case Some{U.Abs{+scheme,+h,+port,+path}}:
      +out : U.Abs = U.Abs{scheme,h,port,path}
      ok = (String.eq(scheme,"http") || String.eq(scheme,"https")) && (port > 0 : U32)
        && host(h) && Bool.not(String.is_empty(h)) && clean(path) && Nat.is_le(String.length(show(out)),2048n)
      Bool.pick(Maybe<&2,U.Abs>,ok,Some{out},None{})

def typed(+s: String) -> Maybe<&2,U.Abs>:
  +low = String.to_lower(s)
  explicit = String.contains(low,"://")
  valid(U.absolute(Bool.pick(String,explicit,s,"https://" ++ s)))

def address(+raw: String) -> Maybe<&2,U.Abs>:
  +s = String.trim(String.take(raw,2049n))
  ok = Nat.is_le(String.length(raw),2048n) && clean(s) && Bool.not(String.is_empty(s))
  Bool.pick(Maybe<&2,U.Abs>,ok,typed(s),None{})

def resolve(base: U.Abs, raw: String) -> Maybe<&2,U.Abs>:
  +s = String.trim(raw)
  ok = Bool.not(String.is_empty(s)) && Nat.is_le(String.length(s),2048n)
  Bool.pick(Maybe<&2,U.Abs>,ok,valid(U.resolve(base,String.take(s,2048n))),None{})
