# Collect <style> sheets once, then compute styles while the DOM still
# retains selectors and ancestry. Reader protocol fields are numeric or
# sanitized by Html. No stylesheet fetches, script execution or local files.
import Base
import ./Address.bend as A
import ./Html.bend as H
import ./Cascade.bend as C
import ./Declarations.bend as D
import ./Style.bend as S
import element-html@0.1.0.2/parse.bend as Parse
import element-html@0.1.0.2/dom.bend as Dom
import bend-kit-url@0.4.1.0/url.bend as U

type Sources is Data:
  Sources{inline: Bool, sheets: List<&2,String>}

def enabled(+attrs: List<&2,Dom.Attr>) -> Bool:
  +mime = String.to_lower(String.trim(H.attr(attrs,"type")))
  +media = String.to_lower(String.trim(H.attr(attrs,"media")))
  (String.is_empty(mime) || String.eq(mime,"text/css"))
    && (String.is_empty(media) || String.eq(media,"screen") || String.eq(media,"all"))

def text(xs: List<&2,Dom.Node>) -> String:
  match xs:
    case Dom.TextNode{s,id} <> tail: s ++ text(tail)
    case _: ""

def collect(fuel: Nat, xs: List<&2,Dom.Node>, +inline: Bool, +acc: List<&2,String>) -> Sources:
  match fuel xs:
    case 1n+n Dom.Element{"style",attrs,children} <> rest:
      collect(n,rest,inline,Bool.pick(List<&2,String>,enabled(attrs),text(children) <> acc,acc))
    case 1n+n Dom.Element{"template",a,c} <> rest:
      collect(n,rest,inline,acc)
    case 1n+n Dom.Element{tag,a,c} <> rest:
      more = inline || Bool.not(String.is_empty(H.attr(a,"style")))
      collect(n,List.append(&2,Dom.Node,c,rest),more,acc)
    case 1n+n node <> rest:
      collect(n,rest,inline,acc)
    case _ _: Sources{inline,List.reverse(&2,String,acc)}

type Context is Data:
  Context{style: S.Style, path: List<&2,C.Node>, prefix: String}

def context(+tag: String, +a: List<&2,Dom.Attr>, parent: Context, rules: List<&2,C.Rule>) -> Context:
  Context{old,path,prev} = parent
  +here : List<&2,C.Node> = C.Node{tag,H.attr(a,"id"),D.words(C.scan(H.attr(a,"class"),False{},0,""))} <> List.take(&2,C.Node,path,15n)
  local = D.parse(C.scan(String.take(H.attr(a,"style"),4096n),False{},0,""))
  props = List.append(&2,D.Prop,local,C.collect(rules,here))
  +style = S.compute(tag,props,old)
  Context{style,here,S.show(style) ++ "\tP"}

def look(c: Context) -> S.Style:
  Context{s,p,k} = c
  s

def key(c: Context) -> String:
  Context{s,p,k} = c
  k

def add_link(r: H.Rows, +url: String, +title: String, style: S.Style, back: String) -> H.Rows:
  H.Rows{tag,pieces,xs,n} = r
  label = Bool.pick(String,String.is_empty(title),url,String.take(title,512n))
  row = S.show(style) ++ "\tA\t" ++ url ++ "\t" ++ label
  H.Rows{back,[],row <> xs,(n + 1 : U32)}

def anchor(r: H.Rows, to: Maybe<&2,U.Abs>, +title: String, style: S.Style, +back: String) -> H.Rows:
  match to:
    case None{}: H.push(H.push(r,title)," ")
    case Some{a}:
      add_link(H.flush(r,back),A.show(a),title,style,back)

type Frame is Data:
  Frame{nodes: List<&2,Dom.Node>, parent: Context, restore: String}

type Walk is Data:
  Walk{stack: List<&2,Frame>, rows: H.Rows}

def element(hidden: Bool, tag: String, +attrs: List<&2,Dom.Attr>, xs: List<&2,Dom.Node>,
  +stack: List<&2,Frame>, +r: H.Rows, +parent: Context, +child: Context, base: U.Abs) -> Walk:
  match hidden tag:
    case True{} _: Walk{stack,r}
    case _ "a":
      Walk{stack,anchor(r,A.resolve(base,H.attr(attrs,"href")),H.label(1024n,xs,[]),look(child),key(parent))}
    case _ +name:
      +block = Bool.not(String.is_empty(H.block(name))) || Bool.not(String.eq(key(child),key(parent)))
      more = H.children(name,attrs,xs)
      after = Bool.pick(String,block,key(parent),"")
      Walk{Frame{more,child,after} <> stack,Bool.pick(H.Rows,block,H.flush(r,key(child)),r)}

def walk(fuel: Nat, todo: Walk, +rules: List<&2,C.Rule>, +base: U.Abs, +body: String) -> String:
  match fuel todo:
    case 0n Walk{xs,r}:
      H.finish(H.flush(r,body))
    case _ Walk{Nil{},r}:
      H.finish(H.flush(r,body))
    case 1n+n Walk{Frame{Nil{},p,+restore} <> rest,+r}:
      next = Bool.pick(H.Rows,String.is_empty(restore),r,H.flush(r,restore))
      walk(n,Walk{rest,next},rules,base,body)
    case 1n+n Walk{Frame{Dom.TextNode{s,id} <> tail,p,end} <> rest,r}:
      walk(n,Walk{Frame{tail,p,end} <> rest,H.push(r,s)},rules,base,body)
    case 1n+n Walk{Frame{Dom.Element{+tag,+attrs,xs} <> tail,+p,end} <> rest,+r}:
      +child = context(tag,attrs,p,rules)
      hide = H.hidden(attrs) || H.skip(tag) || S.hidden(look(child))
      stack : List<&2,Frame> = Frame{tail,p,end} <> rest
      next = element(hide,tag,attrs,xs,stack,r,p,child,base)
      +end_now = (H.count(r) >= 240 : U32)
      done : Walk = Walk{[],H.push(H.flush(r,body),"Parte da página foi omitida nesta versão.")}
      walk(n,Bool.pick(Walk,end_now,done,next),rules,base,body)

def styled(+doc: Dom.Node, base: U.Abs, +rules: List<&2,C.Rule>) -> String:
  root : Context = Context{S.initial(),[],""}
  +html = context("html",Dom.attrs_of(doc),root,rules)
  +node = Parse.body(doc)
  +body = context("body",Dom.attrs_of(node),html,rules)
  +start = key(body)
  stack : List<&2,Frame> = [Frame{Dom.children_of(node),body,""}]
  +out = walk(65536n,Walk{stack,H.Rows{start,[],[],0}},rules,base,start)
  hidden = S.hidden(look(html)) || S.hidden(look(body)) || String.is_empty(out)
  Bool.pick(String,hidden,"","CSS\t" ++ S.show(look(body)) ++ "\n" ++ out)

def render(src: Sources, doc: Dom.Node, base: U.Abs) -> String:
  match src:
    case Sources{False{},Nil{}}:
      H.walk(65536n,Dom.children_of(Parse.body(doc)),base,H.Rows{"P",[],[],0},False{})
    case Sources{i,sheets}:
      styled(doc,base,C.parse(String.join(sheets,"\n")))

def read(url: U.Abs, raw: String) -> String:
  +doc = Parse.parse(raw)
  base = H.base_url(Dom.children_of(Parse.head(doc)),url)
  render(collect(65536n,[doc],False{},[]),doc,base)
