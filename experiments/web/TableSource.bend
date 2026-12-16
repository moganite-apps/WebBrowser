# Legacy table hints rank below the author's stylesheet and inline CSS.
import Base
import ./Cascade.bend as C
import ./Declarations.bend as D
import ./Html.bend as H
import element-html@0.1.0.2/dom.bend as Dom

def number(+s: String, +fallback: U32) -> U32:
  +n = Maybe.default(&2,U32,U32.read(String.trim(String.take(s,6n))),fallback)
  Bool.pick(U32,Nat.is_le(String.length(s),6n) && (n < 10000 : U32),n,fallback)

def dimension(+s: String) -> String:
  Bool.pick(String,String.ends_with(s,"%"),s,s ++ "px")

def padding(tag: String, attrs: List<&2,Dom.Attr>, parent: U32) -> U32:
  match tag:
    case "table": U32.min(64,number(H.attr(attrs,"cellpadding"),1))
    case _: parent

def cell(+pad: U32, +header: Bool) -> List<&2,D.Prop>:
  +v = (pad * 100 : U32)
  title : List<&2,D.Prop> = [D.Prop{"font-weight",1,False{}},D.Prop{"text-align",1,False{}}]
  D.Prop{"padding-top",v,False{}} <> D.Prop{"padding-right",v,False{}} <>
    D.Prop{"padding-bottom",v,False{}} <> D.Prop{"padding-left",v,False{}} <>
    Bool.pick(List<&2,D.Prop>,header,title,[])

def hints(table: Bool, +a: List<&2,Dom.Attr>, rest: List<&2,D.Prop>) -> List<&2,D.Prop>:
  +align = String.to_lower(String.trim(H.attr(a,"align")))
  width = D.prop("width",dimension(String.trim(H.attr(a,"width"))),False{})
  bg = D.prop("background-color",String.to_lower(String.trim(H.attr(a,"bgcolor"))),False{})
  centered : List<&2,D.Prop> = [D.Prop{"margin-left",6000000,False{}},D.Prop{"margin-right",6000000,False{}}]
  pos = Bool.pick(List<&2,D.Prop>,table,Bool.pick(List<&2,D.Prop>,String.eq(align,"center"),centered,[]),D.prop("text-align",align,False{}))
  List.append(&2,D.Prop,width,List.append(&2,D.Prop,bg,List.append(&2,D.Prop,pos,rest)))

def centered(path: List<&2,C.Node>, align: String) -> List<&2,D.Prop>:
  match path align:
    case C.Node{"center",i,c,l} <> rest SNil{}:
      [D.Prop{"margin-left",6000000,False{}},D.Prop{"margin-right",6000000,False{}}]
    case _ _: []

def defaults(tag: String, +attrs: List<&2,Dom.Attr>, pad: U32, path: List<&2,C.Node>) -> List<&2,D.Prop>:
  match tag:
    case "table": hints(True{},attrs,centered(path,H.attr(attrs,"align")))
    case "tr": hints(False{},attrs,[])
    case "td": hints(False{},attrs,cell(pad,False{}))
    case "th": hints(False{},attrs,cell(pad,True{}))
    case _: []

def span(a: List<&2,Dom.Attr>) -> String:
  +n = number(H.attr(a,"colspan"),1)
  "C" ++ U32.show(Bool.pick(U32,((n >= 1) && (n <= 32) : U32),n,1)) ++ ":"

def prefix(tag: String, attrs: List<&2,Dom.Attr>, +props: List<&2,D.Prop>, +mode: U32) -> String:
  match tag mode:
    case "table" 0:
      gap = (number(H.attr(attrs,"cellspacing"),2) * 100 : U32)
      value = Bool.pick(U32,U32.is_eq(C.get(props,"border-collapse",0),1),0,C.get(props,"border-spacing",gap))
      "T" ++ U32.show(value) ++ ":"
    case "tr" 0: "R:"
    # A grid replaces the cell's formatting context. Never emit two
    # role prefixes for one box, which would invalidate the whole reply.
    case _ 5: ""
    case "td" _: span(attrs)
    case "th" _: span(attrs)
    case _ _: ""
