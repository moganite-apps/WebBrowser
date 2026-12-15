import Base
import element-html@0.1.0.2/parse.bend as Parse
import element-html@0.1.0.2/dom.bend as Dom
import bend-kit-url@0.4.1.0/url.bend as U
import ./Address.bend as A

# Reader rows contain only clean text. An optional opaque HTML snapshot travels
# outside those rows in the preview protocol (see Fetch and Content).
def attr(xs: List<&2,Dom.Attr>, +key: String) -> String:
  match xs:
    case Nil{}:
      ""
    case Dom.Attr{name,v} <> rest:
      Bool.pick(String,String.eq(name,key),v,attr(rest,key))

def hidden(xs: List<&2,Dom.Attr>) -> Bool:
  match xs:
    case Nil{}:
      False{}
    case Dom.Attr{k,v} <> rest:
      String.eq(k,"hidden") || hidden(rest)

def skip(tag: String) -> Bool:
  match tag:
    case "script": True{}
    case "style": True{}
    case "template": True{}
    case "svg": True{}
    case "iframe": True{}
    case "canvas": True{}
    case "head": True{}
    case _: False{}

# Collapse whitespace and remove controls, including row and field separators.
def spaces(s: String, +gap: Bool, +rev: String) -> String:
  match s:
    case SNil{}:
      String.reverse(rev)
    case SCon{Chr{+c},rest}:
      +blank = ((c <= 32) || ((c >= 127) && (c <= 160)) || ((c >= 8232) && (c <= 8238)) : U32)
      prefix : String = Bool.pick(String,gap && Bool.not(String.is_empty(rev)),SCon{' ',rev},rev)
      spaces(rest,blank,Bool.pick(String,blank,rev,SCon{Chr{c},prefix}))

def clean(s: String) -> String:
  spaces(s,False{},"")

def children(tag: String, +attrs: List<&2,Dom.Attr>, xs: List<&2,Dom.Node>) -> List<&2,Dom.Node>:
  match tag:
    case "img":
      [Dom.TextNode{attr(attrs,"alt"),0}]
    case name:
      Bool.pick(List<&2,Dom.Node>,skip(name) || hidden(attrs),[],xs)

def label(fuel: Nat, nodes: List<&2,Dom.Node>, rev: List<&2,String>) -> String:
  match fuel nodes:
    case 0n _:
      clean(String.join(List.reverse(&2,String,rev),""))
    case _ Nil{}:
      clean(String.join(List.reverse(&2,String,rev),""))
    case 1n+n Dom.TextNode{s,id} <> rest:
      label(n,rest,s <> rev)
    case 1n+n Dom.Element{tag,attrs,xs} <> rest:
      label(n,List.append(&2,Dom.Node,children(tag,attrs,xs),rest),rev)

def block(tag: String) -> String:
  match tag:
    case "h1": "T"
    case "h2": "H"
    case "h3": "H"
    case "h4": "H"
    case "h5": "H"
    case "h6": "H"
    case "blockquote": "Q"
    case "p": "P"
    case "div": "P"
    case "main": "P"
    case "section": "P"
    case "article": "P"
    case "header": "P"
    case "nav": "P"
    case "footer": "P"
    case "li": "P"
    case "tr": "P"
    case "td": "P"
    case "br": "P"
    case "hr": "P"
    case "pre": "P"
    case _: ""

type Rows is Data:
  Rows{tag: String, pieces: List<&2,String>, rev: List<&2,String>, count: U32}

def count(r: Rows) -> U32:
  Rows{tag,pieces,xs,n} = r
  n

def push(r: Rows, s: String) -> Rows:
  Rows{tag,pieces,xs,n} = r
  Rows{tag,s <> pieces,xs,n}

def flush(r: Rows, next: String) -> Rows:
  Rows{tag,pieces,+xs,+n} = r
  +s = clean(String.join(List.reverse(&2,String,pieces),""))
  +used = Bool.not(String.is_empty(s))
  row = tag ++ "\t" ++ String.take(s,4096n)
  Rows{next,[],Bool.pick(List<&2,String>,used,row <> xs,xs),(n + Bool.to_u32(used) : U32)}

def write_link(r: Rows, a: U.Abs, +title: String) -> Rows:
  Rows{tag,pieces,xs,n} = r
  +url = A.show(a)
  text = Bool.pick(String,String.is_empty(title),url,String.take(title,512n))
  Rows{"P",[],("A\t" ++ url ++ "\t" ++ text) <> xs,(n + 1 : U32)}

def link(r: Rows, to: Maybe<&2,U.Abs>, title: String) -> Rows:
  match to:
    case None{}:
      push(push(r,title)," ")
    case Some{a}:
      write_link(flush(r,"P"),a,title)

def finish(r: Rows) -> String:
  Rows{tag,pieces,xs,n} = r
  String.join(List.reverse(&2,String,xs),"\n")

def push_limit(r: Rows) -> Rows:
  flush(push(flush(r,"P"),"Parte da página foi omitida nesta versão."),"P")

def walk(fuel: Nat, nodes: List<&2,Dom.Node>, +base: U.Abs, +r: Rows, stop: Bool) -> String:
  match fuel nodes stop:
    case 0n _ _:
      finish(push_limit(r))
    case _ _ True{}:
      finish(push_limit(r))
    case _ Nil{} False{}:
      finish(flush(r,"P"))
    case 1n+n Dom.TextNode{s,id} <> rest False{}:
      walk(n,rest,base,push(r,s),False{})
    case 1n+n Dom.Element{"a",+attrs,xs} <> rest False{}:
      +out = Bool.pick(Rows,hidden(attrs),r,link(r,A.resolve(base,attr(attrs,"href")),label(1024n,xs,[])))
      walk(n,rest,base,out,(count(out) >= 240 : U32))
    case 1n+n Dom.Element{+tag,attrs,xs} <> +rest False{}:
      +kind = block(tag)
      +inline = String.is_empty(kind)
      +out = Bool.pick(Rows,inline,r,flush(r,kind))
      more = Bool.pick(List<&2,Dom.Node>,inline || String.eq(tag,"br"),rest,Dom.Element{"br",[],[]} <> rest)
      walk(n,List.append(&2,Dom.Node,children(tag,attrs,xs),more),base,out,(count(out) >= 240 : U32))

def base_url(xs: List<&2,Dom.Node>, +fallback: U.Abs) -> U.Abs:
  match xs:
    case Dom.Element{"base",attrs,cs} <> rest:
      Maybe.default(&2,U.Abs,A.resolve(fallback,attr(attrs,"href")),fallback)
    case other <> rest:
      base_url(rest,fallback)
    case Nil{}:
      fallback

def read(url: U.Abs, raw: String) -> String:
  +doc = Parse.parse(raw)
  base = base_url(Dom.children_of(Parse.head(doc)),url)
  walk(65536n,Dom.children_of(Parse.body(doc)),base,Rows{"P",[],[],0},False{})
