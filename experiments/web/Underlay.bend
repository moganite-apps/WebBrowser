# Reuse the decoded tile and the same antialiased glyph masks as the
# ordinary text path. Only cells touched by a ready background need ink
# over the bitmap. No full-size alpha surface or second glyph cache.
import Base
import ./WebLayout.bend as W
import ./Gallery.bend as G
import ./WebPaint.bend as Paint
import ./Blit.bend as B
import ./Regions.bend as Regions
import ../reader/Paint.bend as R
import ../navigation/Controls.bend as C
import ../navigation/Layout.bend as L
import ../navigation/Paint.bend as P
import ../../../UniiBots/native/window/Draw.bend as D

type Rect is Data:
  Rect{left: U32, top: U32, right: U32, bottom: U32}

def intersects(rect: Rect, +x: U32, +y: U32, +side: U32) -> Bool:
  Rect{l,t,r,b} = rect
  ((x < r) && (x + side > l) && (y < b) && (y + side > t) : U32)

def coverage(rect: Rect, x: U32, y: U32) -> F32:
  Bool.pick(F32,intersects(rect,x,y,1),1.0,0.0)

# A clipped 1x tile can end in the middle of a 2 by 2 sample. Do not
# blend the ink a second time in the untouched half of that square.
def quad(img: Image, ps: D.Prims, +box: Rect, +x: U32, +y: U32) -> Image:
  match img:
    case Qua{Pix{+a},Pix{+b},Pix{+c},Pix{+d}}:
      +xx = (x + 1 : U32)
      +yy = (y + 1 : U32)
      D.Quad.go(ps,(U32.to_f32(x) + 0.5 : F32),(U32.to_f32(y) + 0.5 : F32),x,y,
        W.channel(a,65536),W.channel(a,256),W.channel(a,1),W.channel(b,65536),W.channel(b,256),W.channel(b,1),
        W.channel(c,65536),W.channel(c,256),W.channel(c,1),W.channel(d,65536),W.channel(d,256),W.channel(d,1),
        coverage(box,x,y),coverage(box,xx,y),coverage(box,x,yy),coverage(box,xx,yy))
    case other: other

def ink(n: Nat, hit: Bool, img: Image, +ps: D.Prims, +box: Rect, +x: U32, +y: U32) -> Image:
  match n hit img:
    case _ False{} old: old
    case 0n True{} v: quad(B.quadrants(v),ps,box,x,y)
    case 1n++m True{} Qua{a,b,c,d}:
      +s = U32.shln(2,m)
      +xx = (x + s : U32)
      +yy = (y + s : U32)
      Qua{ink(m,intersects(box,x,y,s),B.quadrants(a),ps,box,x,y),
        ink(m,intersects(box,xx,y,s),B.quadrants(b),ps,box,xx,y),
        ink(m,intersects(box,x,yy,s),B.quadrants(c),ps,box,x,yy),
        ink(m,intersects(box,xx,yy,s),B.quadrants(d),ps,box,xx,yy)}
    case _ _ other: other

def flat(full: Bool, +p: U32, ps: D.Prims, box: Rect, x: U32, y: U32) -> Image:
  match full:
    case True{}: D.Tile.b16(ps,x,y,W.channel(p,65536),W.channel(p,256),W.channel(p,1),0.0,0.0,0.0)
    case False{}: ink(3n,True{},B.quadrants(Pix{p}),ps,box,x,y)

# Solid stretches of a clipped tile only need Draw's standard glyph
# renderer when the whole 16 px square belongs to the picture.
def foreground(img: Image, ps: D.Prims, +box: Rect, +x: U32, +y: U32) -> Image:
  match img box:
    case Pix{+p} Rect{l,t,r,b}:
      full = ((x >= l) && (y >= t) && (x + 16 <= r) && (y + 16 <= b) : U32)
      flat(full,p,ps,box,x,y)
    case other _: ink(3n,True{},other,ps,box,x,y)

def tile(f: D.Filt, img: Image, box: Rect, x: U32, y: U32) -> Image:
  match f:
    case D.Filt{0,r,g,b,dr,dg,db,ps}: img
    case D.Filt{n,r,g,b,dr,dg,db,ps}: foreground(img,ps,box,x,y)

def cell(n: Nat, hit: Bool, img: Image, +ps: D.Prims, +box: Rect, +x: U32, +y: U32) -> Image:
  match n hit img:
    case _ False{} old: old
    case 0n True{} old:
      +l = U32.to_f32(x)
      +t = U32.to_f32(y)
      f = D.Prims.pick(ps,False{},True{},l,t,(l + 16.0 : F32),(t + 16.0 : F32),
        (x + 1024 : U32),(y + 1024 : U32),0,0.0,0.0,0.0,0.0,0.0,0.0,D.PNil{})
      tile(f,old,box,x,y)
    case 1n++m True{} Qua{a,b,c,d}:
      +s = U32.shln(16,m)
      +xx = (x + s : U32)
      +yy = (y + s : U32)
      Qua{cell(m,intersects(box,x,y,s),a,ps,box,x,y),
        cell(m,intersects(box,xx,y,s),b,ps,box,xx,y),
        cell(m,intersects(box,x,yy,s),c,ps,box,x,yy),
        cell(m,intersects(box,xx,yy,s),d,ps,box,xx,yy)}
    case 1n++m True{} +v:
      +s = U32.shln(16,m)
      +xx = (x + s : U32)
      +yy = (y + s : U32)
      Qua{cell(m,intersects(box,x,y,s),v,ps,box,x,y),
        cell(m,intersects(box,xx,y,s),v,ps,box,xx,y),
        cell(m,intersects(box,x,yy,s),v,ps,box,x,yy),
        cell(m,intersects(box,xx,yy,s),v,ps,box,xx,yy)}

def region(ps: D.Prims, img: Image, box: Rect, x: U32, y: U32) -> Image:
  match ps:
    case D.PNil{}: img
    case shapes: cell(2n,True{},B.quadrants(img),shapes,box,x,y)

def compose(n: Nat, hit: Bool, img: Image, +idx: Regions.Index, +box: Rect, +x: U32, +y: U32, +w: U32, +h: U32) -> Image:
  match n hit img:
    case _ False{} old: old
    case 0n True{} old: region(Regions.region(idx,x,y,64,w,h),old,box,x,y)
    case 1n++m True{} Qua{a,b,c,d}:
      +s = U32.shln(64,m)
      +xx = (x + s : U32)
      +yy = (y + s : U32)
      Qua{compose(m,intersects(box,x,y,s),a,idx,box,x,y,w,h),
        compose(m,intersects(box,xx,y,s),b,idx,box,xx,y,w,h),
        compose(m,intersects(box,x,yy,s),c,idx,box,x,yy,w,h),
        compose(m,intersects(box,xx,yy,s),d,idx,box,xx,yy,w,h)}
    case 1n++m True{} +v:
      +s = U32.shln(64,m)
      +xx = (x + s : U32)
      +yy = (y + s : U32)
      Qua{compose(m,intersects(box,x,y,s),v,idx,box,x,y,w,h),
        compose(m,intersects(box,xx,y,s),v,idx,box,xx,y,w,h),
        compose(m,intersects(box,x,yy,s),v,idx,box,x,yy,w,h),
        compose(m,intersects(box,xx,yy,s),v,idx,box,xx,yy,w,h)}

type Page is Data:
  Page{cache: List<&2,G.Entry>, runs: List<&2,R.Run>, marks: List<&2,W.Mark>, model: C.Model,
    offset: U32, scale: U32, width: U32, height: U32, lo: U32, hi: U32}

def ready(hit: Maybe<&2,G.Entry>, page: Page, img: Image, front: List<&2,W.Fill>, rect: Rect, dx: U32, dy: U32) -> Image:
  match hit page rect:
    case Some{G.Entry{asset,Some{B.Bitmap{src,px,py}}}} Page{cache,runs,marks,m,+top,+u,+w,+h,lo,hi} Rect{+l,+t,+r,+b}:
      +shift = (top * u : U32)
      +a = U32.max(t,(lo + shift : U32))
      +stop = U32.min(b,(hi + shift : U32))
      box : Rect = Rect{l,(a - shift : U32),r,(stop - shift : U32)}
      bounds : B.Bounds = B.Bounds{l,t,r,stop,a,(512 * u : U32),src,((px + dx) * u : U32),((py + dy) * u : U32)}
      +depth = R.depth(w,h)
      base = B.paint(16n,2,B.quadrants(img),bounds,0,shift,U32.shln(64,depth))
      +limit = (top + P.height(h,u) + 1 : U32)
      fills = Paint.fills(List.reverse(&2,W.Fill,front),top,limit,U32.to_f32(u),D.PNil{})
      idx = Paint.lines(runs,Paint.within(marks,top,limit),m,top,u,Regions.build(fills))
      compose(depth,True{},B.quadrants(base),idx,box,0,0,w,h)
    case _ _ _: img

def apply(visible: Bool, +page: Page, fill: W.Fill, img: Image, front: List<&2,W.Fill>, rect: Rect) -> Image:
  match visible page fill:
    case True{} Page{cache,runs,marks,m,top,u,w,h,lo,hi} W.Texture{k,x,y,iw,ih,a,b}:
      ready(G.lookup(cache,k),page,img,front,rect,a,b)
    case _ _ _: img

def draw(+f: W.Fill, page: Page, img: Image, front: List<&2,W.Fill>, top: U32, +u: U32, w: U32, +lo: U32, +hi: U32) -> Image:
  match f:
    case W.Texture{k,x,y,iw,ih,a,b}:
      +shift = (top * u : U32)
      +l = (x * u : U32)
      +t = ((L.bar() + y) * u : U32)
      +r = U32.min(w,(l + iw * u : U32))
      +end = (t + ih * u : U32)
      ok = ((l < r) && (t < hi + shift) && (end > lo + shift) && (lo < hi) : U32)
      apply(ok,page,f,img,front,Rect{l,t,r,end})
    case _: img

# Fills arrive front to back. Restore child colors above their parent's
# picture, and keep ordinary img elements in the final foreground pass.
def layers(xs: List<&2,W.Fill>, +page: Page, img: Image, +front: List<&2,W.Fill>) -> Image:
  match xs page:
    case Nil{} _: img
    case +f <> rest Page{cache,runs,marks,m,+top,+u,+w,h,lo,hi}:
      frame = layers(rest,page,img,f <> front)
      draw(f,page,frame,front,top,u,w,lo,hi)

def scan(xs: List<&2,W.Fill>, +all: List<&2,W.Fill>, page: Page, img: Image) -> Image:
  match xs:
    case Nil{}: img
    case W.Texture{k,x,y,w,h,a,b} <> rest: layers(all,page,img,[])
    case _ <> rest: scan(rest,all,page,img)

def paint(paper: W.Paper, +model: C.Model, runs: List<&2,R.Run>, img: Image, u: U32, w: U32, h: U32, lo: U32, hi: U32) -> Image:
  match paper:
    case W.Paper{d,W.Styled{rgb,marks,+boxes,slots},G.State{entry <> rest,job,v}}:
      page : Page = Page{entry <> rest,runs,marks,model,C.offset(model),u,w,h,lo,hi}
      scan(boxes,boxes,page,img)
    case _: img
