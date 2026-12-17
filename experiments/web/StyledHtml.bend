# Compute the cascade while the DOM still has selectors and ancestry.
import Base
import ./Background.bend as Bg
import ./Variables.bend as Vars
import ./StylePool.bend as P
import ./Widths.bend as W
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
  Context{style: S.Style, path: List<&2,C.Node>, prefix: String, box: String, options: String, depth: U32, separate: Bool, cell_padding: U32, env: List<&2,Vars.Binding>, backdrop: Bg.Box}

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

type Bound is Data:
  Bound{value: Context, pool: P.Pool}

def bound_value(b: Bound) -> Context:
  Bound{c,p} = b
  c

def next_pool(b: Bound) -> P.Pool:
  Bound{c,p} = b
  p

type Batch is Data:
  Batch{lines: List<&2,String>, pool: P.Pool}

def lines(b: Batch) -> List<&2,String>:
  Batch{xs,p} = b
  xs

def shared(b: Batch) -> P.Pool:
  Batch{xs,p} = b
  p

def box_key(group: Bool, pool: P.Pool, s: S.Style) -> P.Code:
  match group:
    case True{}: P.intern(pool,s)
    case False{}: P.Code{"",pool}

# Background images do not inherit. Match priority before checking the
# winning URL, so a blocked or reset image cannot expose an earlier one.
def backdrop(xs: List<&2,D.Prop>, best: Maybe<&2,String>) -> String:
  match xs best:
    case Nil{} choice: Maybe.default(&2,String,choice,"")
    case D.Backdrop{v,True{}} <> rest _: v
    case D.Backdrop{v,False{}} <> rest None{}: backdrop(rest,Some{v})
    case p <> rest choice: backdrop(rest,choice)

def picture(src: String, +props: List<&2,D.Prop>) -> Bg.Layer:
  match src:
    case SNil{}: Bg.Flat{}
    case url: Bg.Layer{url,C.get(props,"background-position-x",0),C.get(props,"background-position-y",0),
      C.get(props,"background-width",6000000),C.get(props,"background-height",6000000)}

def layer(raw: String, site: Pic.Site, ps: List<&2,D.Prop>, allowed: Bool) -> Bg.Layer:
  match raw site allowed:
    case SNil{} _ _: Bg.Flat{}
    case url Pic.Site{origin,base} True{}: picture(Pic.candidate(origin,A.resolve(base,url)),ps)
    case _ _ _: Bg.Flat{}

# A simple, empty fixed-size box can stay in the compact picture format.
def compact(l: Bg.Layer, existing: Bool, +props: List<&2,D.Prop>) -> Bg.Box:
  match l existing:
    case Bg.Layer{url,0,0,6000000,6000000} False{}: Bg.box(url,C.get(props,"width",0),C.get(props,"height",0))
    case _ _: Bg.Empty{}

def context(+tag: String, +a: List<&2,Dom.Attr>, parent: Context, rules: List<&2,C.Rule>, pool: P.Pool, site: Pic.Site) -> Bound:
  Context{+old,+path,prev,bk,opts,+depth,sep,parent_pad,inherited,old_bg} = parent
  +here : List<&2,C.Node> = C.Node{tag,H.attr(a,"id"),D.words(C.scan(H.attr(a,"class"),False{},"")),hyperlink(tag,a)} <> List.take(&2,C.Node,path,15n)
  local = D.parse(C.scan(String.take(H.attr(a,"style"),4096n),False{},""))
  +pad = Table.padding(tag,a,parent_pad)
  +matched = List.append(&2,D.Prop,local,C.collect(rules,here))
  +computed = D.compute(D.dynamic(matched),matched,inherited)
  env = D.environment(computed)
  cascade = D.props(computed)
  +props = List.append(&2,D.Prop,cascade,Table.defaults(tag,a,pad,path))
  +style = S.compute(tag,props,old)
  +rel = U32.is_eq(C.get(props,"position",0),1)
  +mode = C.get(props,"display",0)
  +table = Bool.pick(String,(depth < 16 : U32),Table.prefix(tag,a,props,mode),"")
  +existing = (depth < 16 : U32) && (S.grouped(style) || S.grouped(old) || rel || Bool.not(String.is_empty(table)))
  +separate = U32.is_eq(mode,3) || (Bool.not(U32.is_eq(mode,4)) && Bool.not(String.is_empty(H.block(tag))))
  +bg = layer(backdrop(props,None{}),site,props,(depth < 16 : U32) && (separate || existing || String.eq(tag,"body") || String.eq(tag,"a") || String.eq(tag,"span")))
  +group = existing || Bg.active(bg)
  row = Bool.pick(S.Style,group,S.inner(style),style)
  +prefix_pair = P.intern(pool,row)
  prefix = P.key(prefix_pair)
  updated = P.updated(prefix_pair)
  +box_pair = box_key(group,updated,style)
  box = P.key(box_pair)
  after = P.updated(box_pair)
  decor = compact(bg,existing,props)
  Bound{Context{style,here,prefix,box,table ++ Flex.prepare(group,props,mode,rel) ++ Bg.wire(bg),(depth + 1 : U32),separate,pad,env,decor},after}

def box(c: Context) -> String:
  Context{s,p,k,z,o,d,b,pad,env,decor} = c
  z

def look(c: Context) -> S.Style:
  Context{s,p,k,z,o,d,b,pad,env,decor} = c
  s

def key(c: Context) -> String:
  Context{s,p,k,z,o,d,b,pad,env,decor} = c
  k

def options(c: Context) -> String:
  Context{s,p,k,z,o,d,b,pad,env,decor} = c
  o

type Frame is Data:
  Frame{nodes: List<&2,Dom.Node>, parent: Context, back: Maybe<&2,I.Owner>, close: Bool, link: I.Link, start: U32}

type Walk is Data:
  Walk{stack: List<&2,Frame>, rows: I.Rows}

def block(c: Context) -> Bool:
  Context{s,p,k,z,o,d,b,pad,env,decor} = c
  b

# Keep replacement images compact when every descendant was hidden.
def place(src: String, w: U32, h: U32, css: String, link: I.Link, +r: I.Rows) -> I.Rows:
  match src:
    case SNil{}: r
    case url:
      I.Link{to,id} = link
      I.Rows{o,rev,g,xs,n,groups} = r
      parts : List<&2,String> = ["K",url,to,U32.show(w),U32.show(h)]
      I.Rows{o,I.Part{css,parts,id,g} <> rev,False{},xs,(n + 1 : U32),groups}

def restore(back: Maybe<&2,I.Owner>, close: Bool, r: I.Rows) -> I.Rows:
  match back close:
    case None{} _: r
    case Some{owner} True{}: I.end(I.flush(r,owner))
    case Some{owner} False{}: I.flush(r,owner)

def closing(decor: Bg.Box, empty: Bool, close: Bool, back: Maybe<&2,I.Owner>, r: I.Rows, z: String, link: I.Link) -> I.Rows:
  match decor empty close back r:
    case Bg.Box{url,w,h} True{} True{} Some{owner} I.Rows{o,Nil{},g,opening <> tail,n,groups}:
      prev : I.Rows = I.Rows{o,[],False{},tail,(n - 1 : U32),groups}
      I.flush(place(url,w,h,z,link,prev),owner)
    case _ _ cl prev rows: restore(prev,cl,rows)

def finish_box(c: Context, start: U32, link: I.Link, +r: I.Rows, back: Maybe<&2,I.Owner>, close: Bool) -> I.Rows:
  Context{s,p,k,z,o,d,b,pad,env,decor} = c
  empty = U32.is_eq(start,I.count(r)) && Bool.not(I.full(r))
  closing(decor,empty,close,back,r,z,link)

def enter(group: Bool, +c: Context, r: I.Rows) -> I.Rows:
  match group:
    case True{}: I.start(I.flush(r,I.Owner{key(c),True{}}),box(c),options(c))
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
  +r: I.Rows, +child: Context, site: Pic.Site, to: I.Link, back: Maybe<&2,I.Owner>, close: Bool) -> Walk:
  match tag:
    case "img":
      rows = I.picture(Pic.source(site,attrs),r,key(child),to,attrs)
      Walk{stack,restore(back,close,rows)}
    case _: Walk{Frame{xs,child,back,close,to,I.count(r)} <> stack,r}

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
    case Frame{nodes,p,back,close,link,start} <> rest: unwind(rest,restore(back,close,rows))

def limit(stack: List<&2,Frame>, r: I.Rows, +body: String) -> I.Rows:
  rows = I.flush(unwind(stack,r),I.Owner{body,True{}})
  I.text(rows,body,I.Link{"",0},"Parte da página foi omitida nesta versão.")

def bounded(stop: Bool, stack: List<&2,Frame>, r: I.Rows, body: String, next: Walk) -> Walk:
  match stop:
    case False{}: next
    case True{}: Walk{[],limit(stack,r,body)}

def output_lines(rows: H.Rows) -> List<&2,String>:
  H.Rows{tag,pieces,xs,n} = rows
  List.reverse(&2,String,xs)

def finish(+r: I.Rows) -> List<&2,String>:
  output_lines(I.results(I.flush(r,I.owner(r))))

def walk(fuel: Nat, todo: Walk, +rules: List<&2,C.Rule>, +base: Pic.Site, +body: String, +pool: P.Pool) -> Batch:
  match fuel todo:
    case 0n Walk{xs,r}: Batch{finish(limit(xs,r,body)),pool}
    case _ Walk{Nil{},r}: Batch{finish(r),pool}
    case 1n+n Walk{Frame{Nil{},p,back,close,to,start} <> rest,r}:
      painted = finish_box(p,start,to,r,back,close)
      walk(n,Walk{rest,painted},rules,base,body,pool)
    case 1n+n Walk{Frame{Dom.TextNode{s,id} <> tail,+p,back,close,+to,start} <> rest,+r}:
      +stack : List<&2,Frame> = Frame{tail,p,back,close,to,start} <> rest
      next : Walk = Walk{stack,I.text(r,key(p),to,s)}
      walk(n,bounded(I.full(r),stack,r,body,next),rules,base,body,pool)
    case 1n+n Walk{Frame{Dom.Element{+tag,+attrs,xs} <> tail,+p,back,close,+to,start} <> rest,+r}:
      +child_pair = context(tag,attrs,p,rules,pool,base)
      +child = bound_value(child_pair)
      updated = next_pool(child_pair)
      +hide = String.eq(tag,"#comment") || H.hidden(attrs) || H.skip(tag) || S.hidden(look(child))
      +stack : List<&2,Frame> = Frame{tail,p,back,close,to,start} <> rest
      next = element(hide,tag,attrs,xs,stack,r,child,base,to)
      # A hidden element has no row. Its display:none style must not be
      # exported as a drawable entry or consume a slot.
      walk(n,bounded(I.full(r),stack,r,body,next),rules,base,body,Bool.pick(P.Pool,hide,pool,updated))

def records(+doc: Dom.Node, +base: Pic.Site, +rules: List<&2,C.Rule>, pool: P.Pool) -> Batch:
  root : Context = Context{S.initial(),[],"","","",0,False{},1,[],Bg.Empty{}}
  +html = bound_value(context("html",Dom.attrs_of(doc),root,rules,P.Off{},base))
  +node = Parse.body(doc)
  +body = bound_value(context("body",Dom.attrs_of(node),html,rules,P.Off{},base))
  +start = S.show(S.inner(look(body)))
  +wrap = Bool.not(String.is_empty(options(body)))
  +own : I.Owner = I.Owner{start,True{}}
  +rows : I.Rows = I.Rows{own,[],False{},[],0,0}
  +first = Bool.pick(I.Rows,wrap,I.start(rows,start,options(body)),rows)
  stack : List<&2,Frame> = [Frame{Dom.children_of(node),body,Some{own},wrap,I.Link{"",0},I.count(first)}]
  +out_pair = walk(65536n,Walk{stack,first},rules,base,start,pool)
  +out = lines(out_pair)
  updated = shared(out_pair)
  hidden = S.hidden(look(html)) || S.hidden(look(body)) || List.is_empty(&2,String,out)
  Batch{Bool.pick(List<&2,String>,hidden,[],S.show(look(body)) <> out),updated}

def plain(xs: List<&2,String>) -> String:
  match xs:
    case Nil{}: ""
    case css <> rest: "CSS\t" ++ String.join(css <> rest,"\n")

def styled(doc: Dom.Node, base: Pic.Site, rules: List<&2,C.Rule>) -> String:
  xs = lines(records(doc,base,rules,P.Off{}))
  plain(xs)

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

# Keep the rows separate until the final write. Reuse the first profile
# when, for example, the same rules apply on both sides of a range.
def visible_rows(rows: List<&2,String>) -> List<&2,String>:
  match rows:
    case Nil{}: [S.show(S.initial())]
    case xs: xs

def render_width(reuse: Bool, first: List<&2,String>, doc: Dom.Node, base: Pic.Site,
  rules: List<&2,C.Rule>, w: U32, pool: P.Pool) -> Batch:
  match reuse:
    case True{}: Batch{first,pool}
    case False{}:
      +rows_pair = records(doc,base,C.active(rules,w),pool)
      rows = lines(rows_pair)
      after = shared(rows_pair)
      Batch{visible_rows(rows),after}

def versions(points: List<&2,U32>, +doc: Dom.Node, +base: Pic.Site, +rules: List<&2,C.Rule>,
  +first: List<&2,String>, last: List<&2,String>, pool: P.Pool) -> Batch:
  match points:
    case Nil{}: Batch{[],pool}
    case +w <> tail:
      +reuse = W.same(rules,0,w)
      +next_pair = render_width(reuse,first,doc,base,rules,w,pool)
      +next = lines(next_pair)
      updated = shared(next_pair)
      rows = W.changed(W.identical(next,last),reuse,w,next,first)
      +more_pair = versions(tail,doc,base,rules,first,next,updated)
      more = lines(more_pair)
      after = shared(more_pair)
      Batch{List.append(&2,String,rows,more),after}

def bounded_styles(ok: Bool, rows: List<&2,String>, doc: Dom.Node, base: Pic.Site, rules: List<&2,C.Rule>) -> String:
  match ok:
    case True{}: String.join("MQ" <> rows,"\n")
    case False{}: styled(doc,base,W.unconditional(rules))

def pack(more: List<&2,String>, initial: List<&2,String>, pool: P.Pool, doc: Dom.Node, base: Pic.Site, rules: List<&2,C.Rule>) -> String:
  # When all widths agree, send the computed rows once. Walking the
  # entire DOM again just to spell out their CSS wastes the saved work.
  +rows = P.table(pool,List.append(&2,String,W.encode(0,initial,[]),more))
  bounded_styles(W.fits(rows,127998),rows,doc,base,rules)

def layouts(+doc: Dom.Node, +base: Pic.Site, plan: W.Plan) -> String:
  match plan:
    case W.Plan{Nil{},rs}: styled(doc,base,rs)
    case W.Plan{w <> rest,+rs}:
      +data_pair = records(doc,base,C.active(rs,0),P.Pool{0,[]})
      data = lines(data_pair)
      pool = shared(data_pair)
      +initial = visible_rows(data)
      +more_pair = versions(w <> rest,doc,base,rs,initial,initial,pool)
      more = lines(more_pair)
      after = shared(more_pair)
      pack(more,initial,after,doc,base,rs)

def resolve(adaptive: Bool, inline: Bool, +doc: Dom.Node, base: Pic.Site, rules: List<&2,C.Rule>) -> String:
  match adaptive inline:
    case False{} False{}: render_rules(doc,base,rules)
    case False{} True{}: styled(doc,base,rules)
    case True{} _:
      nodes = W.nodes(65536n,[doc],[])
      layouts(doc,base,W.plan(rules,nodes,[],[]))

def output(inline: Bool, doc: Dom.Node, base: Pic.Site, +rules: List<&2,C.Rule>) -> String:
  resolve(W.conditional(rules),inline,doc,base,rules)

def render(p: Page, sheets: List<&2,X.Sheet>) -> String:
  Page{doc,base,X.Plan{inline,xs,jobs}} = p
  output(inline,doc,base,X.merge(xs,sheets,[],32768n))

# Render just the requested CSS width for the first frame. The existing
# optional style job prepares the other widths from the same snapshot.
type Preview is Data:
  Preview{rows: String, responsive: Bool}

def preview_body(rows: String) -> String:
  match rows:
    case SNil{}: "MQ\nW\t0\t" ++ S.show(S.initial())
    case s: s

def first(adaptive: Bool, inline: Bool, doc: Dom.Node, base: Pic.Site, rs: List<&2,C.Rule>, w: U32) -> Preview:
  match adaptive:
    case False{}: Preview{resolve(False{},inline,doc,base,rs),False{}}
    case True{}: Preview{preview_body(styled(doc,base,C.active(rs,w))),True{}}

def preview(p: Page, w: U32) -> Preview:
  Page{doc,base,X.Plan{inline,xs,jobs}} = p
  +rs = X.merge(xs,[],[],32768n)
  first(W.conditional(rs),inline,doc,base,rs,w)

def preview_rows(p: Preview) -> String:
  Preview{rows,adaptive} = p
  rows

def prepare_more(p: Preview) -> Bool:
  Preview{rows,adaptive} = p
  adaptive

def match_embedded(needed: Bool, doc: Dom.Node, base: Pic.Site, rs: List<&2,C.Rule>) -> String:
  match needed:
    case True{}: resolve(True{},True{},doc,base,rs)
    case False{}: ""

# A linked sheet may fail or there may be only embedded media rules.
def embedded(p: Page) -> String:
  Page{doc,base,X.Plan{inline,xs,jobs}} = p
  +rs = X.merge(xs,[],[],32768n)
  match_embedded(W.conditional(rs),doc,base,rs)

def read(url: U.Abs, raw: String) -> String:
  render(parse(url,raw),[])
