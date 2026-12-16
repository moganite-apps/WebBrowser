# Compute the cascade while the DOM still has selectors and ancestry.
import Base
import ./Sheets.bend as X
import ./Address.bend as A
import ./ImageSource.bend as Pic
import ./Html.bend as H
import ./Cascade.bend as C
import ./Declarations.bend as D
import ./Style.bend as S
import ./FlexStyle.bend as Flex
import element-html@0.1.0.2/parse.bend as Parse
import element-html@0.1.0.2/dom.bend as Dom
import bend-kit-url@0.4.1.0/url.bend as U

type Context is Data:
  Context{style: S.Style, path: List<&2,C.Node>, prefix: String, options: String, depth: U32}

def context(+tag: String, +a: List<&2,Dom.Attr>, parent: Context, rules: List<&2,C.Rule>) -> Context:
  Context{+old,path,prev,opts,+depth} = parent
  +here : List<&2,C.Node> = C.Node{tag,H.attr(a,"id"),D.words(C.scan(H.attr(a,"class"),False{},0,""))} <> List.take(&2,C.Node,path,15n)
  local = D.parse(C.scan(String.take(H.attr(a,"style"),4096n),False{},0,""))
  +props = List.append(&2,D.Prop,local,C.collect(rules,here))
  +style = S.compute(tag,props,old)
  +flex = S.flex(style)
  +rel = U32.is_eq(C.get(props,"position",0),1)
  +group = (depth < 16 : U32) && (flex || S.flex(old) || rel)
  row = Bool.pick(S.Style,group,S.inner(style),style)
  Context{style,here,S.show(row) ++ "\tP",Flex.prepare(group,props,flex,rel),(depth + 1 : U32)}

def look(c: Context) -> S.Style:
  Context{s,p,k,o,d} = c
  s

def key(c: Context) -> String:
  Context{s,p,k,o,d} = c
  k

def options(c: Context) -> String:
  Context{s,p,k,o,d} = c
  o

def inside(+c: Context) -> S.Style:
  +style = look(c)
  Bool.pick(S.Style,String.is_empty(options(c)),style,S.inner(style))

def begin(r: H.Rows, style: S.Style, opt: String, tag: String) -> H.Rows:
  H.Rows{t,old,rows,n} = r
  line = S.show(style) ++ "\tF\t" ++ opt
  H.Rows{tag,[],line <> rows,(n + 1 : U32)}

def end(r: H.Rows) -> H.Rows:
  H.Rows{tag,old,rows,n} = r
  H.Rows{tag,old,"E" <> rows,n}

def restore(+r: H.Rows, +back: String, close: Bool) -> H.Rows:
  +next = Bool.pick(H.Rows,String.is_empty(back),r,H.flush(r,back))
  Bool.pick(H.Rows,close,end(next),next)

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

def image(src: String, hidden: Bool, +attrs: List<&2,Dom.Attr>, r: H.Rows, dest: Maybe<&2,U.Abs>,
  style: S.Style, +back: String) -> H.Rows:
  match src hidden:
    case _ True{}: r
    case SNil{} _: anchor(r,dest,H.clean(H.attr(attrs,"alt")),style,back)
    case url _: Pic.row(H.flush(r,back),attrs,url,Pic.href(dest),S.show(style),back)

def linked(xs: List<&2,Dom.Node>, r: H.Rows, dest: Maybe<&2,U.Abs>, +parent: Context,
  back: String, site: Pic.Site, rules: List<&2,C.Rule>) -> H.Rows:
  match xs:
    case Dom.Element{"img",+a,c} <> Nil{}:
      +style = look(context("img",a,parent,rules))
      image(Pic.source(site,a),H.hidden(a) || S.hidden(style),a,r,dest,style,back)
    case other: anchor(r,dest,H.label(1024n,other,[]),inside(parent),back)

type Frame is Data:
  Frame{nodes: List<&2,Dom.Node>, parent: Context, restore: String, close: Bool}

type Walk is Data:
  Walk{stack: List<&2,Frame>, rows: H.Rows}

def visible(tag: String, +attrs: List<&2,Dom.Attr>, xs: List<&2,Dom.Node>, stack: List<&2,Frame>,
  +r: H.Rows, +parent: Context, +child: Context, +site: Pic.Site, rules: List<&2,C.Rule>, +group: Bool) -> Walk:
  match tag:
    case "a":
      rows = linked(xs,r,A.resolve(Pic.base(site),H.attr(attrs,"href")),child,key(parent),site,rules)
      Walk{stack,restore(rows,Bool.pick(String,group,key(parent),""),group)}
    case "img":
      rows = image(Pic.source(site,attrs),False{},attrs,r,None{},inside(child),key(parent))
      Walk{stack,restore(rows,Bool.pick(String,group,key(parent),""),group)}
    case +name:
      +block = group || Bool.not(String.is_empty(H.block(name))) || Bool.not(String.eq(key(child),key(parent)))
      more = H.children(name,attrs,xs)
      after = Bool.pick(String,block,key(parent),"")
      Walk{Frame{more,child,after,group} <> stack,Bool.pick(H.Rows,block,H.flush(r,key(child)),r)}

def open_box(group: Bool, +child: Context, r: H.Rows) -> H.Rows:
  match group:
    case False{}: r
    case True{}: begin(H.flush(r,key(child)),look(child),options(child),key(child))

def element(hidden: Bool, tag: String, attrs: List<&2,Dom.Attr>, xs: List<&2,Dom.Node>,
  stack: List<&2,Frame>, +r: H.Rows, parent: Context, +child: Context, site: Pic.Site, rules: List<&2,C.Rule>) -> Walk:
  match hidden:
    case True{}: Walk{stack,r}
    case False{}:
      +group = Bool.not(String.is_empty(options(child)))
      rows = open_box(group,child,r)
      visible(tag,attrs,xs,stack,rows,parent,child,site,rules,group)

# A limit can fall inside a group. Close just the active ancestors before
# emitting the notice, so a partial page is still a valid document.
def unwind(xs: List<&2,Frame>, +rows: H.Rows) -> H.Rows:
  match xs:
    case Nil{}: rows
    case Frame{nodes,p,back,close} <> rest: unwind(rest,Bool.pick(H.Rows,close,end(rows),rows))

def limit(stack: List<&2,Frame>, r: H.Rows, +body: String) -> H.Rows:
  rows = unwind(stack,H.flush(r,body))
  H.flush(H.push(rows,"Parte da página foi omitida nesta versão."),body)

def bounded(stop: Bool, stack: List<&2,Frame>, r: H.Rows, body: String, next: Walk) -> Walk:
  match stop:
    case False{}: next
    case True{}: Walk{[],limit(stack,r,body)}

def walk(fuel: Nat, todo: Walk, +rules: List<&2,C.Rule>, +base: Pic.Site, +body: String) -> String:
  match fuel todo:
    case 0n Walk{xs,r}:
      H.finish(limit(xs,r,body))
    case _ Walk{Nil{},r}:
      H.finish(H.flush(r,body))
    case 1n+n Walk{Frame{Nil{},p,back,close} <> rest,+r}:
      next = restore(r,back,close)
      walk(n,Walk{rest,next},rules,base,body)
    case 1n+n Walk{Frame{Dom.TextNode{s,id} <> tail,p,back,close} <> rest,r}:
      walk(n,Walk{Frame{tail,p,back,close} <> rest,H.push(r,s)},rules,base,body)
    case 1n+n Walk{Frame{Dom.Element{+tag,+attrs,xs} <> tail,+p,back,close} <> rest,+r}:
      +child = context(tag,attrs,p,rules)
      hide = String.eq(tag,"#comment") || H.hidden(attrs) || H.skip(tag) || S.hidden(look(child))
      +stack : List<&2,Frame> = Frame{tail,p,back,close} <> rest
      next = element(hide,tag,attrs,xs,stack,r,p,child,base,rules)
      walk(n,bounded((H.count(r) >= 240 : U32),stack,r,body,next),rules,base,body)

def styled(+doc: Dom.Node, base: Pic.Site, +rules: List<&2,C.Rule>) -> String:
  root : Context = Context{S.initial(),[],"","",0}
  +html = context("html",Dom.attrs_of(doc),root,rules)
  +node = Parse.body(doc)
  +body = context("body",Dom.attrs_of(node),html,rules)
  +start = key(body)
  +wrap = Bool.not(String.is_empty(options(body)))
  +rows : H.Rows = H.Rows{start,[],[],0}
  first = Bool.pick(H.Rows,wrap,begin(rows,S.inner(look(body)),options(body),start),rows)
  stack : List<&2,Frame> = [Frame{Dom.children_of(node),body,start,wrap}]
  +out = walk(65536n,Walk{stack,first},rules,base,start)
  hidden = S.hidden(look(html)) || S.hidden(look(body)) || String.is_empty(out)
  Bool.pick(String,hidden,"","CSS\t" ++ S.show(look(body)) ++ "\n" ++ out)

type Page is Data:
  Page{doc: Dom.Node, base: Pic.Site, plan: X.Plan}

def parse(+url: U.Abs, raw: String) -> Page:
  +doc = Parse.parse(raw)
  +base = H.base_url(Dom.children_of(Parse.head(doc)),url)
  Page{doc,Pic.Site{url,base},X.plan(doc,url,base)}

def requests(p: Page) -> List<&2,String>:
  Page{doc,base,X.Plan{i,xs,jobs}} = p
  jobs

def render_rules(doc: Dom.Node, base: Pic.Site, rules: List<&2,C.Rule>) -> String:
  match rules:
    case Nil{}:
      H.walk(65536n,Dom.children_of(Parse.body(doc)),Pic.base(base),H.Rows{"P",[],[],0},False{})
    case r <> rs: styled(doc,base,r <> rs)

def render(p: Page, sheets: List<&2,X.Sheet>) -> String:
  match p:
    case Page{doc,base,X.Plan{False{},xs,jobs}}:
      render_rules(doc,base,X.merge(xs,sheets,[],32768n))
    case Page{doc,base,X.Plan{True{},xs,jobs}}:
      styled(doc,base,X.merge(xs,sheets,[],32768n))

def read(url: U.Abs, raw: String) -> String:
  render(parse(url,raw),[])
