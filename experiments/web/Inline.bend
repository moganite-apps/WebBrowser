# Word boundaries and style boundaries are independent. A line is a list
# of runs, each of which can contain several words. Only reflow measures it.
import Base
import ./Content.bend as C
import ./Style.bend as S
import ./Flex.bend as X
import ../reader/Flow.bend as F
import ../../../UniiBots/native/window/Font.bend as Font

type Ink is Data:
  Ink{serial: U32, font: F.Style, fg: U32, bg: U32, underline: U32, id: U32, to: String,
    src: String, up: U32, down: U32, bold: U32}

type Token is Data:
  Word{ink: Ink, value: String, advance: F32, gap: F32, image: Bool}
  Break{}

type Part is Data:
  Part{ink: Ink, x: F32, width: F32, words: List<&2,String>}

type Row is Data:
  Row{up: U32, down: U32, used: F32, parts: List<&2,Part>}

# Use the same baseline as reader/Paint.glyphs, in logical pixels.
def baseline(st: F.Style) -> U32:
  F.Style{Font.Face{+asc,desc,gs},+size,+h,g,r,b,c} = st
  base = F32.round(((U32.to_f32(h) - (asc + desc) * size) * 0.5 + asc * size : F32))
  U32.min(h,F32.to_u32(F32.max(0.0,base)))

def empty(+st: F.Style) -> Row:
  +up = baseline(st)
  Row{up,(F.height(st) - up : U32),0.0,[]}

def words(xs: List<&2,String>, +ink: Ink, gap: F32, +space: F32, out: List<&2,Token>) -> List<&2,Token>:
  match xs:
    case Nil{}: out
    case +value <> rest:
      Ink{i,st,fg,bg,u,id,to,src,a,b,weight} = ink
      word : Token = Word{ink,value,F.measure(st,value),gap,False{}}
      words(rest,ink,space,space,word <> out)

def bitmap(s: S.Style, st: F.Style, serial: U32, id: U32, to: String, src: String, h: U32) -> Ink:
  S.Style{fg,bg,z,line,bold,al,u,hide,t,r,b,l,p,q,d,e,css,m} = s
  Ink{serial,st,fg,bg,0,id,to,src,h,0,bold}

def tokens(src: String, +s: S.Style, +st: F.Style, text: String, aw: U32, ah: U32, gap: Bool, serial: U32,
  id: U32, to: String, w: U32, vh: U32, out: List<&2,Token>) -> List<&2,Token>:
  match src:
    case SNil{}:
      S.Style{fg,bg,z,line,bold,al,u,hide,t,r,b,l,p,q,d,e,css,m} = s
      +font = st
      +up = baseline(font)
      ink : Ink = Ink{serial,font,fg,bg,u,id,to,"",up,(F.height(font) - up : U32),bold}
      +space = F.measure(font," ")
      words(String.split(text,' '),ink,Bool.pick(F32,gap,space,0.0),space,out)
    case url:
      +style = s
      +font = st
      +dims = X.picture(style,aw,ah,w,vh)
      ink = bitmap(style,font,serial,id,to,url,X.height(dims))
      Word{ink,text,U32.to_f32(X.width(dims)),Bool.pick(F32,gap,F.measure(font," "),0.0),True{}} <> out

def flatten(xs: List<&2,C.Span>, +fs: F.Fonts, +w: U32, +vh: U32, +serial: U32,
  prior: U32, count: U32, out: List<&2,Token>) -> List<&2,Token>:
  match xs:
    case Nil{}: List.reverse(&2,Token,out)
    case C.Break{} <> rest: flatten(rest,fs,w,vh,serial,prior,count,Break{} <> out)
    case C.Run{+s,gap,+key,to,text,src,a,b} <> rest:
      +link = (key > 0 : U32)
      +n = (count + Bool.to_u32(link && Bool.not(U32.is_eq(prior,key))) : U32)
      next = tokens(src,s,X.font(s,fs),text,a,b,gap,serial,Bool.pick(U32,link,n,0),to,w,vh,out)
      flatten(rest,fs,w,vh,(serial + 1 : U32),key,n,next)

def number(i: Ink) -> U32:
  Ink{n,st,fg,bg,u,id,to,src,a,b,weight} = i
  n

def extend(xs: List<&2,Part>, +ink: Ink, +x: F32, +len: F32, +text: String) -> List<&2,Part>:
  match xs:
    case Nil{}: [Part{ink,x,len,[text]}]
    case Part{+prev,+start,old,+ws} <> +tail:
      single : Part = Part{ink,x,len,[text]}
      joined : Part = Part{ink,start,(x + len - start : F32),text <> ws}
      Bool.pick(List<&2,Part>,U32.is_eq(number(prev),number(ink)),joined <> tail,
        single <> Part{prev,start,old,ws} <> tail)

def add(row: Row, +ink: Ink, text: String, +len: F32, gap: F32) -> Row:
  Row{a,b,+used,rev} = row
  Ink{n,st,fg,bg,u,id,to,src,up,down,weight} = ink
  +x = (used + Bool.pick(F32,(used > 0.0 : F32),gap,0.0) : F32)
  Row{U32.max(a,up),U32.max(b,down),(x + len : F32),extend(rev,ink,x,len,text)}

# At a break opportunity, measure the rest of the unbroken word even
# when it crosses several tags (including punctuation after a link).
def ahead(xs: List<&2,Token>, check: Bool) -> F32:
  match xs check:
    case Word{i,s,w,g,False{}} <> rest True{}:
      +next = (g <= 0.0 : F32)
      (Bool.pick(F32,next,w,0.0) + ahead(rest,next) : F32)
    case _ _: 0.0

def used(row: Row) -> F32:
  Row{a,b,w,xs} = row
  w

def wrap(xs: List<&2,Token>, +limit: F32, +blank: Row, +current: Row, prev_image: Bool,
  +rows: List<&2,Row>) -> List<&2,Row>:
  match xs:
    case Nil{}:
      out = Bool.pick(List<&2,Row>,(used(current) > 0.0 : F32),current <> rows,rows)
      List.reverse(&2,Row,out)
    case Break{} <> rest: wrap(rest,limit,blank,blank,False{},current <> rows)
    case Word{ink,text,+width,+gap,+image} <> +rest:
      +can = (gap > 0.0 : F32) || prev_image || image
      +x = used(current)
      end = (x + gap + width + ahead(rest,can && Bool.not(image)) : F32)
      +split = can && ((x > 0.0) && (end > limit) : F32)
      row = add(Bool.pick(Row,split,blank,current),ink,text,width,gap)
      wrap(rest,limit,blank,row,image,Bool.pick(List<&2,Row>,split,current <> rows,rows))

def layout(spans: List<&2,C.Span>, style: S.Style, +fs: F.Fonts, +width: U32, vh: U32, id: U32) -> List<&2,Row>:
  +base = empty(X.font(style,fs))
  stream = flatten(spans,fs,width,vh,0,0,id,[])
  wrap(stream,U32.to_f32(width),base,base,False{},[])
