# Static images only. Accept passive geometry with no DOM, URL resolution
# or style fetches. Reject the entire result on unsupported elements.
import Base
import ./SvgPaint.bend as Ink
import ./SvgTags.bend as K
import element-html@0.1.0.2/dom.bend as D
import ./Values.bend as V
import ./Photo.bend as T
import ./Aspect.bend as A
import ./SvgPath.bend as P
import ./SvgRaster.bend as R

def scalar(n: P.Number) -> F32:
  match n:
    case P.Number{v,SNil{}}: v
    case P.Number{v,"px"}: v
    case _: (0.0 - 100000.0 : F32)

def length(s: String, fallback: F32) -> F32:
  match s:
    case SNil{}: fallback
    case t: scalar(P.number(String.trim(t)))

# Fit the root viewport to the CSS box, then apply SVG's xMidYMid
# transform inside it. An explicit intrinsic pair can differ from viewBox.
def box(+x: F32, +y: F32, +w: F32, +h: F32, area: A.Rect) -> Maybe<&2,R.View>:
  A.Rect{+a,+b,+dw,+dh} = area
  +s = F32.min((dw / F32.max(w,0.001) : F32),(dh / F32.max(h,0.001) : F32))
  valid = ((w >= 0.001) && (h >= 0.001) : F32)
  l = (a + (dw - w * s) * 0.5 - x * s : F32)
  t = (b + (dh - h * s) * 0.5 - y * s : F32)
  clip : R.Box = R.Box{a,b,(a + dw : F32),(b + dh : F32)}
  Bool.pick(Maybe<&2,R.View>,valid,Some{R.View{l,t,s,clip}},None{})

def viewbox(xs: List<&2,P.Token>, key: T.Asset, +iw: F32, +ih: F32) -> Maybe<&2,R.View>:
  match xs:
    case P.Num{x} <> P.Num{y} <> P.Num{+w} <> P.Num{+h} <> Nil{}:
      +pair = ((iw >= 0.001) && (ih >= 0.001) : F32)
      area = A.place(key,Bool.pick(F32,pair,iw,w),Bool.pick(F32,pair,ih,h),False{})
      box(x,y,w,h,area)
    case _: None{}

def frame(raw: String, +attrs: List<&2,D.Attr>, +key: T.Asset) -> Maybe<&2,R.View>:
  match raw:
    case SNil{}:
      +w = length(D.attr_go(attrs,"width",""),U32.to_f32(T.width(key)))
      +h = length(D.attr_go(attrs,"height",""),U32.to_f32(T.height(key)))
      box(0.0,0.0,w,h,A.place(key,w,h,False{}))
    case s: viewbox(P.scan(s),key,length(D.attr_go(attrs,"width",""),0.0),length(D.attr_go(attrs,"height",""),0.0))

def rect(+x: F32, +y: F32, +w: F32, +h: F32) -> Maybe<&2,List<&2,P.Edge>>:
  +b = (y + h : F32)
  +r = (x + w : F32)
  good = ((x >= 0.0 - 65536.0) && (y >= 0.0 - 65536.0) && (w > 0.0) && (h > 0.0) : F32)
  Bool.pick(Maybe<&2,List<&2,P.Edge>>,good,Some{[P.Edge{x,y,x,b,4294967295},P.Edge{r,y,r,b,1}]},None{})

def oval(+x: F32, +y: F32, +rx: F32, +ry: F32) -> Maybe<&2,List<&2,P.Edge>>:
  +cx = (rx * 0.55228475 : F32)
  +cy = (ry * 0.55228475 : F32)
  +l = (x - rx : F32)
  +r = (x + rx : F32)
  +t = (y - ry : F32)
  +b = (y + ry : F32)
  +a : P.Point = P.Pt{x,t}
  +u : P.Point = P.Pt{r,y}
  +v : P.Point = P.Pt{x,b}
  +z : P.Point = P.Pt{l,y}
  one = P.curve(4n,a,P.Pt{(x + cx : F32),t},P.Pt{r,(y - cy : F32)},u,[])
  two = P.curve(4n,u,P.Pt{r,(y + cy : F32)},P.Pt{(x + cx : F32),b},v,one)
  three = P.curve(4n,v,P.Pt{(x - cx : F32),b},P.Pt{l,(y + cy : F32)},z,two)
  four = P.curve(4n,z,P.Pt{l,(y - cy : F32)},P.Pt{(x - cx : F32),t},a,three)
  good = ((x >= 0.0 - 65536.0) && (y >= 0.0 - 65536.0) && (rx > 0.0) && (ry > 0.0) : F32)
  Bool.pick(Maybe<&2,List<&2,P.Edge>>,good,Some{four},None{})

def geometry(tag: String, +a: List<&2,D.Attr>) -> Maybe<&2,List<&2,P.Edge>>:
  match tag:
    case "rect": rect(length(D.attr_go(a,"x",""),0.0),length(D.attr_go(a,"y",""),0.0),length(D.attr_go(a,"width",""),0.0),length(D.attr_go(a,"height",""),0.0))
    case "circle":
      +r = length(D.attr_go(a,"r",""),0.0)
      oval(length(D.attr_go(a,"cx",""),0.0),length(D.attr_go(a,"cy",""),0.0),r,r)
    case "ellipse": oval(length(D.attr_go(a,"cx",""),0.0),length(D.attr_go(a,"cy",""),0.0),length(D.attr_go(a,"rx",""),0.0),length(D.attr_go(a,"ry",""),0.0))
    case "polygon": P.path(P.Op{'M'} <> P.scan(D.attr_go(a,"points","")))
    case "path": P.path(P.scan(D.attr_go(a,"d","")))
    case _: None{}

def allowed(name: String, +tag: String, +v: String) -> Bool:
  match name:
    case "xml:space": String.eq(v,"preserve")
    case "style": String.eq(tag,"svg") && String.starts_with(v,"enable-background:new ")
      && Nat.is_le(String.length(v),128n) && Bool.not(String.contains(V.inside(v),";"))
    case "xmlns": String.eq(v,"http://www.w3.org/2000/svg")
    case "preserveAspectRatio": String.eq(v,"xMidYMid") || String.eq(v,"xMidYMid meet")
    case "fill-rule": String.eq(v,"nonzero") || String.eq(v,"evenodd")
    case "stroke": String.eq(v,"none")
    case "rx": String.eq(tag,"ellipse")
    case "ry": String.eq(tag,"ellipse")
    case key: List.contains(~String,~String.eq,["viewBox","width","height","fill","id","class","version","role",
      "aria-label","aria-hidden","focusable","xmlns:xlink","x","y","cx","cy","r","d","points"],key)

def attributes(xs: List<&2,D.Attr>, +tag: String) -> Bool:
  match xs:
    case Nil{}: True{}
    case D.Attr{name,v} <> rest: allowed(name,tag,v) && attributes(rest,tag)

def valid(ink: R.Ink) -> Bool:
  match ink:
    case R.Solid{c}: (c <= 16777216 : U32)
    case _: True{}

type Parent is Data:
  Parent{tag: String, fill: R.Ink, even: Bool}

type Build is Data:
  Build{stack: List<&2,Parent>, layers: List<&2,R.Layer>, left: U32}
  Failed{}

def clear(ink: R.Ink) -> Bool:
  match ink:
    case R.Solid{c}: U32.is_eq(c,V.clear())
    case _: False{}

def add(weight: U32, es: Maybe<&2,List<&2,P.Edge>>, view: R.View, +fill: R.Ink, even: Bool, stack: List<&2,Parent>,
  +layers: List<&2,R.Layer>, +left: U32) -> Build:
  match es:
    case Some{+edges}:
      +n = (weight * U32.from_nat(List.length(&2,P.Edge,edges)) : U32)
      layer : R.Layer = R.Layer{fill,even,0,R.place(edges,view)}
      painted = Bool.pick(List<&2,R.Layer>,clear(fill),layers,layer <> layers)
      Bool.pick(Build,(n <= left : U32),Build{stack,painted,(left - n : U32)},Failed{})
    case _: Failed{}

def shape(+name: String, a: List<&2,D.Attr>, view: R.View, fill: R.Ink, even: Bool,
  stack: List<&2,Parent>, layers: List<&2,R.Layer>, left: U32) -> Build:
  match fill:
    case R.Hidden{}:
      ok = List.contains(~String,~String.eq,["rect","circle","ellipse","polygon","path"],name)
      Bool.pick(Build,ok,Build{stack,layers,left},Failed{})
    case ink:
      # Retain the old primitive limit and allow longer compound paths.
      weight = Bool.pick(U32,String.eq(name,"path"),1,6)
      add(weight,geometry(name,a),view,ink,even,stack,layers,left)

def element(ok: Bool, tag: String, a: List<&2,D.Attr>, view: R.View, fill: R.Ink, even: Bool,
  stack: List<&2,Parent>, layers: List<&2,R.Layer>, left: U32) -> Build:
  match ok tag:
    case False{} _: Failed{}
    case _ "g": Build{stack,layers,left}
    case _ "title": Build{stack,layers,left}
    case _ "desc": Build{stack,layers,left}
    case _ name: shape(name,a,view,fill,even,stack,layers,left)

def begin(table: Ink.Table, +tag: String, +a: List<&2,D.Attr>, short: Bool, view: R.View, +parent: Parent,
  tail: List<&2,Parent>, layers: List<&2,R.Layer>, left: U32) -> Build:
  Parent{+old,c,odd} = parent
  +fill = Ink.fill(table,a,c)
  +rule = D.attr_go(a,"fill-rule","")
  +even = String.eq(rule,"evenodd") || (String.is_empty(rule) && odd)
  +prev : List<&2,Parent> = parent <> tail
  stack = Bool.pick(List<&2,Parent>,short,prev,Parent{tag,fill,even} <> prev)
  ok = (String.eq(old,"svg") || String.eq(old,"g")) && valid(fill) && attributes(a,tag)
    && Nat.is_le(List.length(&2,Parent,prev),8n)
  element(ok,tag,a,view,fill,even,stack,layers,left)

def advance(table: Ink.Table, token: K.Tok, st: Build, view: R.View) -> Build:
  match token st:
    case K.TComment{msg} s: s
    case K.TText{raw} Build{Parent{+tag,c,e} <> rest,ls,n}:
      ok = String.eq(tag,"title") || String.eq(tag,"desc") || String.is_empty(String.trim(raw))
      Bool.pick(Build,ok,Build{Parent{tag,c,e} <> rest,ls,n},Failed{})
    case K.TText{raw} Build{Nil{},ls,n}:
      Bool.pick(Build,String.is_empty(String.trim(raw)),Build{[],ls,n},Failed{})
    case K.TEnd{tag} Build{Parent{expected,c,e} <> rest,ls,n}:
      Bool.pick(Build,String.eq(tag,expected),Build{rest,ls,n},Failed{})
    case K.TStart{tag,a,short} Build{p <> rest,ls,n}: begin(table,tag,a,short,view,p,rest,ls,n)
    case _ _: Failed{}

def walk(n: Nat, xs: List<&2,K.Tok>, state: Build, +view: R.View, key: T.Asset, +table: Ink.Table) -> String:
  match n xs state table:
    case _ _ _ Ink.Invalid{}: ""
    case _ Nil{} Build{Nil{},first <> rest,left} _: R.render(key,view,first <> rest)
    case _ _ Failed{} _: ""
    case 1n+k K.TStart{"style",a,False{}} <> K.TText{s} <> K.TEnd{"style"} <> rest Build{p <> ps,l,r} t:
      walk(k,rest,Build{p <> ps,l,r},view,key,Ink.sheet(a,s,t))
    case 1n+k K.TStart{"linearGradient",a,False{}} <> K.TStart{"stop",b,True{}} <> K.TStart{"stop",c,True{}} <> K.TEnd{"linearGradient"} <> rest Build{p <> ps,l,r} t:
      walk(k,rest,Build{p <> ps,l,r},view,key,Ink.gradient(a,b,c,view,t))
    case 1n+k x <> rest s +t: walk(k,rest,advance(t,x,s,view),view,key,t)
    case _ _ _ _: ""

def root(ok: Bool, view: Maybe<&2,R.View>, fill: R.Ink, even: Bool, xs: List<&2,K.Tok>, key: T.Asset) -> String:
  match ok view:
    case True{} Some{+v}: walk(128n,xs,Build{[Parent{"svg",fill,even}],[],3072},v,key,Ink.empty())
    case _ _: ""

def start(xs: List<&2,K.Tok>, +key: T.Asset) -> String:
  match xs:
    case K.TComment{msg} <> rest: start(rest,key)
    case K.TText{raw} <> rest: Bool.pick(String,String.is_empty(String.trim(raw)),start(rest,key),"")
    case K.TStart{"svg",+a,False{}} <> rest:
      +fill = Ink.fill(Ink.empty(),a,R.Solid{0})
      view = frame(D.attr_go(a,"viewBox",""),a,key)
      ok = T.valid(T.width(key),T.height(key)) && attributes(a,"svg") && valid(fill)
      root(ok,view,fill,String.eq(D.attr_go(a,"fill-rule",""),"evenodd"),rest,key)
    case _: ""

def accept(ok: Bool, key: T.Asset, src: String) -> String:
  match ok:
    case True{}: start(K.tokenize(src),key)
    case False{}: ""

def decode(key: T.Asset, +src: String) -> String:
  ok = Nat.is_le(String.length(src),24576n) && Bool.not(String.contains(src,"&"))
  accept(ok,key,src)
