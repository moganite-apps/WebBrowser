# Only the XML syntax used by the static image profile. Quoted attributes
# are mandatory. No entity table, HTML error recovery or nested documents.
import Base
import element-html@0.1.0.2/dom.bend as D

type Tok is Data:
  TStart{name: String, attrs: List<&2,D.Attr>, short: Bool}
  TEnd{name: String}
  TText{raw: String}
  TComment{raw: String}
  Invalid{}

type Mode is Data:
  Name{rev: String}
  Gap{}
  Field{rev: String}
  Equal{key: String}
  Quote{key: String}
  Value{key: String, q: Char, rev: String}
  After{}

def seen(xs: List<&2,D.Attr>, +key: String) -> Bool:
  match xs:
    case Nil{}: False{}
    case D.Attr{name,v} <> rest: String.eq(name,key) || seen(rest,key)

def attribute(end: Bool, key: String, rev: String, attrs: List<&2,D.Attr>) -> List<&2,D.Attr>:
  match end:
    case True{}: D.Attr{key,String.reverse(rev)} <> attrs
    case False{}: attrs

def start(white: Bool, +c: Char, rev: String) -> Mode:
  match white:
    case True{}: Equal{String.reverse(rev)}
    case False{}: Field{SCon{c,rev}}

def finish(white: Bool, rev: String) -> String:
  match white:
    case True{}: String.reverse(rev)
    case False{}: ""

def tag(s: String, mode: Mode, +name: String, +attrs: List<&2,D.Attr>) -> Tok:
  match s mode:
    case SNil{} Name{rev}: TStart{String.reverse(rev),attrs,False{}}
    case SNil{} Gap{}: TStart{name,attrs,False{}}
    case SNil{} After{}: TStart{name,attrs,False{}}
    case "/" Name{rev}: TStart{String.reverse(rev),attrs,True{}}
    case "/" Gap{}: TStart{name,attrs,True{}}
    case "/" After{}: TStart{name,attrs,True{}}
    case SCon{+c,rest} Name{+rev}:
      +ws = Char.is_space(c)
      tag(rest,Bool.pick(Mode,ws,Gap{},Name{SCon{c,rev}}),finish(ws,rev),attrs)
    case SCon{+c,rest} Gap{}:
      tag(rest,Bool.pick(Mode,Char.is_space(c),Gap{},Field{SCon{c,""}}),name,attrs)
    case SCon{'=',rest} Field{rev}: tag(rest,Quote{String.reverse(rev)},name,attrs)
    case SCon{+c,rest} Field{+rev}:
      tag(rest,start(Char.is_space(c),c,rev),name,attrs)
    case SCon{'=',rest} Equal{key}: tag(rest,Quote{key},name,attrs)
    case SCon{+c,rest} Equal{key}: Bool.pick(Tok,Char.is_space(c),tag(rest,Equal{key},name,attrs),Invalid{})
    case SCon{+c,rest} Quote{+key}:
      +quote = Char.is_eq(c,Chr{34}) || Char.is_eq(c,Chr{39})
      next = Bool.pick(Mode,quote,Value{key,c,""},Quote{key})
      Bool.pick(Tok,(quote || Char.is_space(c)) && Bool.not(seen(attrs,key)),tag(rest,next,name,attrs),Invalid{})
    case SCon{+c,rest} Value{+key,+q,+rev}:
      +end = Char.is_eq(c,q)
      next = Bool.pick(Mode,end,After{},Value{key,q,SCon{c,rev}})
      fields = attribute(end,key,rev,attrs)
      tag(rest,next,name,fields)
    case SCon{c,rest} After{}: Bool.pick(Tok,Char.is_space(c),tag(rest,Gap{},name,attrs),Invalid{})
    case _ _: Invalid{}

def item(s: String) -> Tok:
  match s:
    case SCon{'/',rest}: TEnd{String.trim_end(rest)}
    case SCon{'!',+rest}:
      # Recognize only this inert legacy marker. Never resolve a DTD.
      legacy = String.eq(rest,"DOCTYPE svg PUBLIC \"-//W3C//DTD SVG 1.1//EN\" \"http://www.w3.org/Graphics/SVG/1.1/DTD/svg11.dtd\"")
      Bool.pick(Tok,legacy || (String.starts_with(rest,"--") && String.ends_with(rest,"--")),TComment{""},Invalid{})
    case SCon{'?',+rest}:
      Bool.pick(Tok,String.starts_with(rest,"xml ") && String.ends_with(rest,"?"),TComment{""},Invalid{})
    case raw: tag(raw,Name{""},"",[])

def part(xs: List<&2,String>, +tail: List<&2,Tok>) -> List<&2,Tok>:
  match xs:
    case raw <> +text <> Nil{}:
      more = Bool.pick(List<&2,Tok>,String.is_empty(String.trim(text)),tail,TText{text} <> tail)
      item(raw) <> more
    case _: [Invalid{}]

def tags(n: Nat, xs: List<&2,String>) -> List<&2,Tok>:
  match n xs:
    case _ Nil{}: []
    case 1n+k s <> rest: part(String.split(s,'>'),tags(k,rest))
    case _ _: [Invalid{}]

def document(xs: List<&2,String>) -> List<&2,Tok>:
  match xs:
    case prefix <> rest: Bool.pick(List<&2,Tok>,String.is_empty(String.trim(prefix)),tags(128n,rest),[])
    case _: []

def tokenize(s: String) -> List<&2,Tok>:
  document(String.split(s,'<'))
