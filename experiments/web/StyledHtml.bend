# Compute the cascade while the DOM still has selectors and ancestry.
import Base
import ./InlineSource.bend as I
import ./TableSource.bend as Table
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
  Context{style: S.Style, path: List<&2,C.Node>, prefix: String, options: String, depth: U32, separate: Bool, cell_padding: U32}

def has_href(attrs: List<&2,Dom.Attr>) -> Bool:
  match attrs:
    case Nil{}: False{}
    case Dom.Attr{"href",value} <> rest: True{}
    case a <> rest: has_href(rest)

def hyperlink(tag: String, attrs: List<&2,Dom.Attr>) -> Bool:
  match tag:
    case "a": has_href(attrs)
    case "area": has_href(attrs)
    case _: False{}

def context(+tag: String, +a: List<&2,Dom.Attr>, parent: Context, rules: List<&2,C.Rule>) -> Context:
  Context{+old,+path,prev,opts,+depth,sep,parent_pad} = parent
  +here : List<&2,C.Node> = C.Node{tag,H.attr(a,"id"),D.words(C.scan(H.attr(a,"class"),False{},0,"")),hyperlink(tag,a)} <> List.take(&2,C.Node,path,15n)
  local = D.parse(C.scan(String.take(H.attr(a,"style"),4096n),False{},0,""))
  +pad = Table.padding(tag,a,parent_pad)
  cascade = List.append(&2,D.Prop,local,C.collect(rules,here))
  +props = List.append(&2,D.Prop,cascade,Table.defaults(tag,a,pad,path))
  +style = S.compute(tag,props,old)
  +flex = S.flex(style)
  +rel = U32.is_eq(C.get(props,"position",0),1)
  +mode = C.get(props,"display",0)
  +table = Bool.pick(String,(depth < 16 : U32),Table.prefix(tag,a,props,mode),"")
  +group = (depth < 16 : U32) && (flex || S.flex(old) || rel || Bool.not(String.is_empty(table)))
  row = Bool.pick(S.Style,group,S.inner(style),style)
  separate = U32.is_eq(mode,3) || (Bool.not(U32.is_eq(mode,4)) && Bool.not(String.is_empty(H.block(tag))))
  Context{style,here,S.show(row),table ++ Flex.prepare(group,props,flex,rel),(depth + 1 : U32),separate,pad}

def look(c: Context) -> S.Style:
  Context{s,p,k,o,d,b,pad} = c
  s

def key(c: Context) -> String:
  Context{s,p,k,o,d,b,pad} = c
  k

def options(c: Context) -> String:
  Context{s,p,k,o,d,b,pad} = c
  o

type Frame is Data:
  Frame{nodes: List<&2,Dom.Node>, parent: Context, back: Maybe<&2,I.Owner>, close: Bool, link: I.Link}

type Walk is Data:
  Walk{stack: List<&2,Frame>, rows: I.Rows}

def block(c: Context) -> Bool:
  Context{s,p,k,o,d,b,pad} = c
  b

def restore(back: Maybe<&2,I.Owner>, close: Bool, r: I.Rows) -> I.Rows:
  match back close:
    case None{} _: r
    case Some{owner} True{}: I.end(I.flush(r,owner))
    case Some{owner} False{}: I.flush(r,owner)

def enter(group: Bool, +c: Context, r: I.Rows) -> I.Rows:
  match group:
    case True{}: I.start(I.flush(r,I.Owner{key(c),True{}}),S.show(look(c)),options(c))
    case False{}: I.flush(r,I.Owner{key(c),False{}})

def open_box(separate: Bool, group: Bool, c: Context, r: I.Rows) -> I.Rows:
  match separate:
    case True{}: enter(group,c,r)
    case False{}: r

def destination(tag: String, a: List<&2,Dom.Attr>, site: Pic.Site, prior: I.Link, i: U32) -> I.Link:
  match tag:
    case "a":
      +to = Pic.href(A.resolve(Pic.base(site),H.attr(a,"href")))
      I.Link{to,Bool.pick(U32,String.is_empty(to),0,(i + 1 : U32))}
    case _: prior

def visit(tag: String, +attrs: List<&2,Dom.Attr>, xs: List<&2,Dom.Node>, stack: List<&2,Frame>,
  r: I.Rows, +child: Context, site: Pic.Site, to: I.Link, back: Maybe<&2,I.Owner>, close: Bool) -> Walk:
  match tag:
    case "img":
      rows = I.picture(Pic.source(site,attrs),r,key(child),to,attrs)
      Walk{stack,restore(back,close,rows)}
    case _: Walk{Frame{xs,child,back,close,to} <> stack,r}

def visible(tag: String, +attrs: List<&2,Dom.Attr>, xs: List<&2,Dom.Node>, stack: List<&2,Frame>,
  +r: I.Rows, +child: Context, +site: Pic.Site, link: I.Link) -> Walk:
  match tag:
    case "br": Walk{stack,I.line(r)}
    case +name:
      +group = Bool.not(String.is_empty(options(child)))
      +separate = group || block(child)
      +back = Bool.pick(Maybe<&2,I.Owner>,separate,Some{I.owner(r)},None{})
      +ready = open_box(separate,group,child,r)
      +to = destination(name,attrs,site,link,I.count(ready))
      visit(name,attrs,xs,stack,ready,child,site,to,back,group)

def element(hidden: Bool, tag: String, attrs: List<&2,Dom.Attr>, xs: List<&2,Dom.Node>,
  stack: List<&2,Frame>, r: I.Rows, child: Context, site: Pic.Site, link: I.Link) -> Walk:
  match hidden:
    case True{}: Walk{stack,r}
    case False{}: visible(tag,attrs,xs,stack,r,child,site,link)

def unwind(xs: List<&2,Frame>, rows: I.Rows) -> I.Rows:
  match xs:
    case Nil{}: rows
    case Frame{nodes,p,back,close,link} <> rest: unwind(rest,restore(back,close,rows))

def limit(stack: List<&2,Frame>, r: I.Rows, +body: String) -> I.Rows:
  rows = I.flush(unwind(stack,r),I.Owner{body,True{}})
  I.text(rows,body,I.Link{"",0},"Parte da página foi omitida nesta versão.")

def bounded(stop: Bool, stack: List<&2,Frame>, r: I.Rows, body: String, next: Walk) -> Walk:
  match stop:
    case False{}: next
    case True{}: Walk{[],limit(stack,r,body)}

def walk(fuel: Nat, todo: Walk, +rules: List<&2,C.Rule>, +base: Pic.Site, +body: String) -> String:
  match fuel todo:
    case 0n Walk{xs,r}: I.finish(limit(xs,r,body))
    case _ Walk{Nil{},r}: I.finish(r)
    case 1n+n Walk{Frame{Nil{},p,back,close,to} <> rest,r}:
      walk(n,Walk{rest,restore(back,close,r)},rules,base,body)
    case 1n+n Walk{Frame{Dom.TextNode{s,id} <> tail,+p,back,close,+to} <> rest,+r}:
      +stack : List<&2,Frame> = Frame{tail,p,back,close,to} <> rest
      next : Walk = Walk{stack,I.text(r,key(p),to,s)}
      walk(n,bounded(I.full(r),stack,r,body,next),rules,base,body)
    case 1n+n Walk{Frame{Dom.Element{+tag,+attrs,xs} <> tail,+p,back,close,+to} <> rest,+r}:
      +child = context(tag,attrs,p,rules)
      hide = String.eq(tag,"#comment") || H.hidden(attrs) || H.skip(tag) || S.hidden(look(child))
      +stack : List<&2,Frame> = Frame{tail,p,back,close,to} <> rest
      next = element(hide,tag,attrs,xs,stack,r,child,base,to)
      walk(n,bounded(I.full(r),stack,r,body,next),rules,base,body)

def styled(+doc: Dom.Node, base: Pic.Site, +rules: List<&2,C.Rule>) -> String:
  root : Context = Context{S.initial(),[],"","",0,False{},1}
  +html = context("html",Dom.attrs_of(doc),root,rules)
  +node = Parse.body(doc)
  +body = context("body",Dom.attrs_of(node),html,rules)
  +start = S.show(S.inner(look(body)))
  +wrap = Bool.not(String.is_empty(options(body)))
  +own : I.Owner = I.Owner{start,True{}}
  +rows : I.Rows = I.Rows{own,[],False{},[],0,0}
  first = Bool.pick(I.Rows,wrap,I.start(rows,start,options(body)),rows)
  stack : List<&2,Frame> = [Frame{Dom.children_of(node),body,Some{own},wrap,I.Link{"",0}}]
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
