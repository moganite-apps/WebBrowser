# A single, bounded CSS image URL. Keep the original path case and reject
# ambiguous input instead of letting punctuation leak into the row protocol.
import Base
import ./Values.bend as V
import ./Address.bend as A
import bend-kit-url@0.4.1.0/url.bend as U

def end_char(q: Char, rev: String) -> String:
  match rev:
    case SCon{c,rest}: Bool.pick(String,Char.is_eq(c,q),String.reverse(rest),"")
    case _: ""

def ends(q: Char, s: String) -> String:
  end_char(q,String.reverse(s))

def unquote(s: String) -> String:
  match s:
    case SCon{Chr{34},v}: ends(Chr{34},v)
    case SCon{Chr{39},v}: ends(Chr{39},v)
    case v: v

def path(+s: String) -> Maybe<&2,String>:
  ok = A.clean(s) && Bool.not(String.is_empty(s) || String.starts_with(s,"#")
    || String.contains(s,"(") || String.contains(s,")") || String.contains(s,"\"") || String.contains(s,"'"))
    && Nat.is_le(String.length(s),2048n)
  Bool.pick(Maybe<&2,String>,ok,Some{s},None{})

def function(prefix: String, +s: String) -> Maybe<&2,String>:
  match prefix:
    case "none": Bool.pick(Maybe<&2,String>,String.eq(String.to_lower(s),"none"),Some{""},None{})
    case "url(": path(unquote(String.trim(ends(')',String.drop(s,4n)))))
    case _: None{}

def read(+s: String) -> Maybe<&2,String>:
  function(String.to_lower(String.take(s,4n)),s)

# Bind relative paths to the final stylesheet URL, including after a
# redirect. Embedded sheets and inline declarations use the HTML base.
def target(base: U.Abs, dest: Maybe<&2,U.Abs>) -> String:
  match dest:
    case Some{+url}: Bool.pick(String,A.same_origin(base,url),A.show(url),"")
    case _: ""

def absolute(+base: U.Abs, s: String) -> String:
  match s:
    case SNil{}: ""
    case path: target(base,A.resolve(base,path))

type Box is Data:
  Box{url: String, width: U32, height: U32}
  Empty{}

def box(+url: String, +w: U32, +h: U32) -> Box:
  # The existing reader reserves static pictures from positive CSS pixels.
  ok = Bool.not(String.is_empty(url)) && ((w >= 100) && (w < 1000000) && (h >= 100) && (h < 1000000)
    && ((w >= 150) || (h >= 150)) : U32)
  Bool.pick(Box,ok,Box{url,V.pixels(w,0,0,0),V.pixels(h,0,0,0)},Empty{})
