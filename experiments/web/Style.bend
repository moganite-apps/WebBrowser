import Base
import ./Values.bend as V
import ./Declarations.bend as D
import ./Cascade.bend as C

# The worker computes the cascade once. Viewport-dependent lengths are
# resolved at layout, so resize never repeats CSS parsing or selector matching.
type Style is Data:
  Style{fg: U32, bg: U32, size: U32, line: U32, bold: U32, align: U32, under: U32, hidden: U32,
    mt: U32, mr: U32, mb: U32, ml: U32, pt: U32, pr: U32, pb: U32, pl: U32, width: U32, limit: U32}

def initial() -> Style:
  Style{0,16777215,16,5000120,0,0,0,0,0,0,0,0,0,0,0,0,6000000,6000000}

def hidden(s: Style) -> Bool:
  Style{fg,bg,z,l,w,a,u,h,t,r,b,x,i,j,k,o,p,q} = s
  U32.is_eq(h,1)

# Flex and grid both need independent boxes for their direct children.
def grouped(s: Style) -> Bool:
  Style{fg,bg,z,l,w,a,u,h,t,r,b,x,i,j,k,o,p,q} = s
  U32.is_eq(h,2)

# The enclosing box already owns margins, padding and sizing.
def inner(s: Style) -> Style:
  Style{fg,bg,z,l,w,a,u,h,t,r,b,x,i,j,k,o,p,q} = s
  Style{fg,bg,z,l,w,a,u,0,0,0,0,0,0,0,0,0,6000000,6000000}

def heading(t: String) -> U32:
  match t:
    case "h1": 200
    case "h2": 150
    case "h3": 117
    case "h4": 100
    case "h5": 83
    case "h6": 67
    case _: 0

def compute(+tag: String, +props: List<&2,D.Prop>, parent: Style) -> Style:
  Style{+fg,bg,+em,line,bold,align,under,h,t,r,b,x,i,j,k,o,p,q} = parent
  +scale = heading(tag)
  +title = (scale > 0 : U32)
  +link = String.eq(tag,"a")
  +body = String.eq(tag,"body")
  +para = String.eq(tag,"p") || String.eq(tag,"blockquote")
  +plain = Bool.pick(U32,title,(1000000 + scale : U32),1000100)
  +size = U32.max(8,U32.min(96,V.pixels(C.get(props,"font-size",plain),em,em,em)))
  +lh = C.get(props,"line-height",line)
  line_code = Bool.pick(U32,(lh >= 5000000 : U32),lh,(U32.min(240,V.pixels(lh,size,size,size)) * 100 : U32))
  +margin = Bool.pick(U32,body,800,0)
  +gap = Bool.pick(U32,title,1000067,Bool.pick(U32,para,1000100,margin))
  +ink = C.get(props,"color",Bool.pick(U32,link,238,fg))
  +back = C.get(props,"background-color",V.clear())
  +display = C.get(props,"display",0)
  Style{Bool.pick(U32,U32.is_eq(ink,V.clear()),fg,ink),Bool.pick(U32,U32.is_eq(back,V.clear()),bg,back),size,line_code,
    C.get(props,"font-weight",Bool.pick(U32,title || String.eq(tag,"strong") || String.eq(tag,"b"),1,bold)),
    C.get(props,"text-align",align),C.get(props,"text-decoration",Bool.pick(U32,link,1,under)),
    Bool.pick(U32,U32.is_eq(display,5),2,Bool.pick(U32,(display < 3 : U32),display,0)),C.get(props,"margin-top",gap),C.get(props,"margin-right",margin),
    C.get(props,"margin-bottom",gap),C.get(props,"margin-left",margin),
    C.get(props,"padding-top",0),C.get(props,"padding-right",0),C.get(props,"padding-bottom",0),C.get(props,"padding-left",0),
    C.get(props,"width",6000000),C.get(props,"max-width",6000000)}

def show(s: Style) -> String:
  Style{fg,bg,size,line,bold,align,under,hidden,mt,mr,mb,ml,pt,pr,pb,pl,width,limit} = s
  String.join([U32.show(fg),U32.show(bg),U32.show(size),U32.show(line),U32.show(bold),U32.show(align),
    U32.show(under),U32.show(hidden),U32.show(mt),U32.show(mr),U32.show(mb),U32.show(ml),U32.show(pt),
    U32.show(pr),U32.show(pb),U32.show(pl),U32.show(width),U32.show(limit)],",")

def number(s: String) -> U32:
  Maybe.default(&2,U32,U32.read(s),V.invalid())

def numbers(xs: List<&2,U32>) -> Maybe<&2,Style>:
  match xs:
    case +fg <> +bg <> +size <> +line <> +bold <> +align <> +under <> +hidden <> +mt <> +mr <> +mb <> +ml <> +pt <> +pr <> +pb <> +pl <> +width <> +limit <> Nil{}:
      ok = ((fg <= 16777215) && (bg <= 16777215) && (size >= 8) && (size <= 96) && (line < 6000000)
        && (bold <= 1) && (align <= 2) && (under <= 1) && (hidden <= 2) && (hidden % 2 < 1)
        && (mt <= 6000000) && (mr <= 6000000) && (mb <= 6000000) && (ml <= 6000000)
        && (pt < 5000000) && (pr < 5000000) && (pb < 5000000) && (pl < 5000000)
        && (width <= 6000000) && (limit <= 6000000) : U32)
      Bool.pick(Maybe<&2,Style>,ok,Some{Style{fg,bg,size,line,bold,align,under,hidden,mt,mr,mb,ml,pt,pr,pb,pl,width,limit}},None{})
    case _: None{}

def decode(xs: List<&2,String>) -> List<&2,U32>:
  match xs:
    case Nil{}: []
    case x <> rest: number(x) <> decode(rest)

def read(s: String) -> Maybe<&2,Style>:
  numbers(decode(String.split(String.take(s,160n),',')))
