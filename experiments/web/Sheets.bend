# Collect the source order separately from the bounded download queue.
import Base
import ./Media.bend as M
import ./Address.bend as A
import ./ImageSource.bend as Pic
import ./Html.bend as H
import ./Cascade.bend as C
import ./Declarations.bend as D
import element-html@0.1.0.2/dom.bend as Dom
import bend-kit-url@0.4.1.0/url.bend as U

type Source is Data:
  Embedded{css: String, widths: List<&2,M.Range>}
  Linked{url: String, widths: List<&2,M.Range>}

type Plan is Data:
  Plan{inline: Bool, sources: List<&2,Source>, requests: List<&2,String>}

type Sheet is Data:
  Sheet{url: String, rules: List<&2,C.Rule>}

def media(attrs: List<&2,Dom.Attr>) -> List<&2,M.Range>:
  M.attr(String.trim(H.attr(attrs,"media")))

def enabled(+attrs: List<&2,Dom.Attr>) -> Bool:
  +mime = String.to_lower(String.trim(H.attr(attrs,"type")))
  (String.is_empty(mime) || String.eq(mime,"text/css"))
    && Bool.not(List.is_empty(&2,M.Range,media(attrs)))

def excluded(xs: List<&2,Dom.Attr>) -> Bool:
  match xs:
    case Nil{}: False{}
    case Dom.Attr{"disabled",v} <> rest: True{}
    case Dom.Attr{"integrity",v} <> rest: True{}
    case a <> rest: excluded(rest)

def eligible(+attrs: List<&2,Dom.Attr>) -> Bool:
  +rel = D.words(String.to_lower(H.clean(H.attr(attrs,"rel"))))
  List.contains(~String,~String.eq,rel,"stylesheet") && enabled(attrs)
    && Bool.not(List.contains(~String,~String.eq,rel,"alternate") || excluded(attrs))

def checked(origin: U.Abs, dest: Maybe<&2,U.Abs>) -> Maybe<&2,U.Abs>:
  match dest:
    case Some{+a}: Bool.pick(Maybe<&2,U.Abs>,A.same_origin(origin,a),Some{a},None{})
    case _: None{}

def link(ok: Bool, origin: U.Abs, base: U.Abs, +href: String) -> Maybe<&2,U.Abs>:
  match ok:
    case True{}: checked(origin,A.resolve(base,href))
    case False{}: None{}

def add(to: Maybe<&2,U.Abs>, widths: List<&2,M.Range>, plan: Plan) -> Plan:
  match to:
    case None{}: plan
    case Some{dest}:
      Plan{i,+xs,+jobs} = plan
      +url = A.show(dest)
      +seen = List.contains(~String,~String.eq,jobs,url)
      +room = Nat.is_le(List.length(&2,String,jobs),2n)
      next = Bool.pick(List<&2,String>,room && Bool.not(seen),url <> jobs,jobs)
      Plan{i,Bool.pick(List<&2,Source>,room || seen,Linked{url,widths} <> xs,xs),next}

def text(xs: List<&2,Dom.Node>) -> String:
  match xs:
    case Dom.TextNode{s,id} <> tail: s ++ text(tail)
    case _: ""

# Do not discard inline boundaries on pages that have no stylesheet.
# A standalone link between blocks still uses the small reader.
def mixed(xs: List<&2,Dom.Node>, prev: Bool, anchor: Bool) -> Bool:
  match xs:
    case Nil{}: False{}
    case Dom.TextNode{s,id} <> rest: anchor || mixed(rest,True{},False{})
    case Dom.Element{+tag,a,c} <> rest:
      +link = String.eq(tag,"a")
      (prev && link) || mixed(rest,link,link)

def markup(+tag: String, xs: List<&2,Dom.Node>) -> Bool:
  String.eq(tag,"table") || String.eq(tag,"strong") || String.eq(tag,"b") || String.eq(tag,"br") || String.eq(tag,"span")
    || mixed(xs,False{},False{})

def collect(fuel: Nat, xs: List<&2,Dom.Node>, +origin: U.Abs, +base: U.Abs, plan: Plan) -> Plan:
  match fuel xs:
    case 1n+n Dom.Element{"style",+attrs,children} <> rest:
      Plan{i,+ss,js} = plan
      next = Bool.pick(List<&2,Source>,enabled(attrs),Embedded{text(children),media(attrs)} <> ss,ss)
      collect(n,rest,origin,base,Plan{i,next,js})
    case 1n+n Dom.Element{"link",+a,cs} <> rest:
      dest = link(eligible(a),origin,base,H.attr(a,"href"))
      collect(n,rest,origin,base,add(dest,media(a),plan))
    case 1n+n Dom.Element{"template",a,c} <> rest:
      collect(n,rest,origin,base,plan)
    case 1n+n Dom.Element{"noscript",a,c} <> rest:
      collect(n,rest,origin,base,plan)
    case 1n+n Dom.Element{"img",+a,c} <> rest:
      Plan{i,ss,js} = plan
      needed = Bool.not(String.is_empty(Pic.source(Pic.Site{origin,base},a)) && String.is_empty(H.attr(a,"style")))
      collect(n,rest,origin,base,Plan{i || needed,ss,js})
    case 1n+n Dom.Element{tag,a,+c} <> rest:
      Plan{i,ss,js} = plan
      more = i || Bool.not(String.is_empty(H.attr(a,"style"))) || markup(tag,c)
      collect(n,List.append(&2,Dom.Node,c,rest),origin,base,Plan{more,ss,js})
    case 1n+n node <> rest: collect(n,rest,origin,base,plan)
    case _ _:
      Plan{i,ss,js} = plan
      Plan{i,List.reverse(&2,Source,ss),List.reverse(&2,String,js)}

def plan(doc: Dom.Node, origin: U.Abs, base: U.Abs) -> Plan:
  collect(65536n,[doc],origin,base,Plan{False{},[],[]})

def lookup(xs: List<&2,Sheet>, +url: String) -> List<&2,C.Rule>:
  match xs:
    case Nil{}: []
    case Sheet{key,rules} <> rest:
      Bool.pick(List<&2,C.Rule>,String.eq(url,key),rules,lookup(rest,url))

# Later sources win ties. A malformed or very long linked sheet cannot
# swallow a following <style>. Repeated links keep their cascade positions.
def merge(xs: List<&2,Source>, +sheets: List<&2,Sheet>, acc: List<&2,C.Rule>, +budget: Nat) -> List<&2,C.Rule>:
  match xs:
    case Nil{}: List.sort(~C.Rule,~C.higher,acc)
    case Embedded{css,widths} <> rest:
      +text = String.take(css,budget)
      more = List.take(&2,C.Rule,List.append(&2,C.Rule,C.restrict(C.unsorted(text),widths),acc),192n)
      merge(rest,sheets,more,Nat.sub(budget,String.length(text)))
    case Linked{url,widths} <> rest:
      more = List.take(&2,C.Rule,List.append(&2,C.Rule,C.restrict(lookup(sheets,url),widths),acc),192n)
      merge(rest,sheets,more,budget)
