# Keep the native controls separate from document layout. Only visible glyph
# runs from the same page at the same width and scale may be reused.
import Base
import ./Underlay.bend as Under
import ./Regions.bend as Regions
import ./Gallery.bend as G
import ./Blit.bend as Blit
import ../navigation/History.bend as H
import ../navigation/Pages.bend as Pages
import ./WebLayout.bend as Layout
import ./PhotoPaint.bend as Photos
import ./WebPaint.bend as WebPaint
import ./Browser.bend as B
import ./Field.bend as E
import ../navigation/Toolbar.bend as T
import ../navigation/Layout.bend as L
import ../navigation/Controls.bend as C
import ./Events.bend as Events
import ../navigation/Paint.bend as P
import ../navigation/Bins.bend as Bins
import ../navigation/Desktop.bend as W
import ../reader/Flow.bend as F
import ../reader/Paint.bend as R
import ../../../UniiBots/native/window/Font.bend as Font
import ../../../UniiBots/native/window/Draw.bend as D
import ../../../UniiBots/native/window/Text.bend as Text
import ../../../UniiBots/native/window/Web.bend as Web
import ../../../UniiBots/native/window/Tokens.bend as K

def same_mode(a: B.Mode, b: B.Mode) -> Bool:
  match a b:
    case B.Reading{} B.Reading{}:
      True{}
    case B.Loading{x,h,j} B.Loading{y,i,k}:
      String.eq(x,y)
    case B.Editing{E.Edit{a,b,x},e} B.Editing{E.Edit{c,d,y},f}:
      String.eq(a,c) && String.eq(b,d) && U32.is_eq(Bool.to_u32(x),Bool.to_u32(y)) && String.eq(e,f)
    case _ _:
      False{}

def same_update(a: B.Update, b: B.Update) -> Bool:
  match a b:
    case B.Applied{} B.Applied{}: True{}
    case B.Applied{} _: False{}
    case _ B.Applied{}: False{}
    case _ _: True{}

def same_page(p: B.Page, q: B.Page) -> Bool:
  B.Page{a,i,l,r,u} = p
  B.Page{b,j,k,z,v} = q
  W.same(a,b) && same_update(u,v)
    && U32.is_eq(G.version(Layout.gallery(i)),G.version(Layout.gallery(j)))

def same(s: B.State, t: B.State) -> Bool:
  B.State{p,x,c} = s
  B.State{q,y,d} = t
  same_page(p,q) && same_mode(x,y)

# The caller checks geometry. A change in focus or in the error banner
# below the toolbar must still repaint the page.
def same_body(a: B.State, b: B.State) -> Bool:
  match a b:
    case B.State{p,B.Editing{x,e},c} B.State{q,B.Editing{y,f},d}:
      String.eq(e,f) && same_page(p,q)
    case _ _: False{}

def message(m: B.Mode) -> String:
  match m:
    case B.Editing{e,err}:
      err
    case B.Loading{u,h,j}:
      "Carregando…"
    case B.Reading{}:
      ""

def reuse(s: B.State, t: B.State) -> Bool:
  B.State{+a,x,c} = s
  B.State{+b,y,d} = t
  String.eq(B.current(a),B.current(b)) && String.eq(message(x),message(y))
    && U32.is_eq(Bool.to_u32(B.refreshed(a)),Bool.to_u32(B.refreshed(b)))

def active(m: B.Mode) -> Bool:
  match m:
    case B.Editing{e,err}: True{}
    case _: False{}

def selected(m: B.Mode) -> Bool:
  match m:
    case B.Editing{E.Edit{a,b,s},err}: s
    case _: False{}

# Fit the suffix left of the insertion point, then show as much of the
# right side as fits. In read mode always show the start of the origin.
def suffix(s: String, +gs: List<&2,Font.Glyph>, +limit: F32, +out: String, done: Bool) -> String:
  match s done:
    case SCon{+c,rest} False{}:
      +room = (limit - Text.Text.width(SCon{c,""},gs,14.0,0.0) : F32)
      +end = (room < 0.0 : F32)
      suffix(rest,gs,room,Bool.pick(String,end,out,SCon{c,out}),end)
    case _ _:
      out

def before(m: B.Mode, gs: List<&2,Font.Glyph>, width: F32) -> String:
  match m:
    case B.Editing{E.Edit{a,b,False{}},err}:
      suffix(String.reverse(a),gs,width,"",False{})
    case _:
      ""

def field_text(m: B.Mode, value: String, left: String) -> String:
  match m:
    case B.Editing{E.Edit{a,b,False{}},err}:
      left ++ b
    case _:
      value

# Match Text.run's pen advances exactly, including fractional origins.
# Skip only glyphs ending well before the first tile we will repaint.
def ink(label: String, +gs: List<&2,Font.Glyph>, +u: F32, +x: F32, w: F32, alpha: F32,
  icon: D.Prims, +edge: F32, skip: Bool) -> D.Prims:
  match label skip:
    case SCon{c,tail} True{}:
      +next = Text.Text.width(SCon{c,""},gs,(14.0 * u : F32),x)
      ink(tail,gs,u,next,w,alpha,icon,edge,(next < edge : F32))
    case text _:
      Text.Text.run(text,gs,(14.0 * u : F32),x,(31.0 * u : F32),0.08,0.13,0.15,
        alpha,(w - 22.0 * u : F32),(9.0 * u : F32),icon)

def placeholder() -> String:
  "Digite um endereço"

def address(+mode: B.Mode, +value: String, +fs: F.Fonts, +width: U32, +u: F32, tail: D.Prims, +edge: F32) -> D.Prims:
  F.Fonts{Font.Face{asc,desc,+gs},bold} = fs
  +w = U32.to_f32(width)
  +room = (w / u - 192.0 : F32)
  +focus = active(mode)
  +sel = selected(mode)
  +empty = String.is_empty(value)
  +left = before(mode,gs,room)
  +label = String.take(Bool.pick(String,empty,placeholder(),field_text(mode,value,left)),240n)
  +size = Text.Text.width(left,gs,14.0,0.0)
  +green : Web.Col = Web.Col{0.0,0.40,0.34,1.0}
  +bg = T.gradient(K.K.bg0(False{}),K.K.bg1(False{}),w,(52.0 * u : F32),tail)
  outline = T.box(134.0,6.0,(w / u - 144.0 : F32),40.0,12.0,green,u,bg)
  +box = T.box(136.0,8.0,(w / u - 148.0 : F32),36.0,10.0,Web.Col{1.0,1.0,1.0,0.96},u,
    Bool.pick(D.Prims,focus,outline,bg))
  mark = T.box(175.0,15.0,F32.min((room + 8.0 : F32),(Text.Text.width(label,gs,14.0,0.0) + 4.0 : F32)),
    22.0,3.0,Web.Col{0.78,0.91,0.88,1.0},u,box)
  +base = Bool.pick(D.Prims,sel,mark,box)
  cursor = T.box((177.0 + size : F32),16.0,1.5,20.0,0.6,green,u,base)
  icon = T.icon(4,148.0,u,K.K.dim(False{}),Bool.pick(D.Prims,focus && Bool.not(sel),cursor,base))
  +origin = (179.0 * u : F32)
  ink(label,gs,u,origin,w,Bool.pick(F32,empty,0.58,1.0),icon,edge,(origin < edge : F32))

def bar(+model: C.Model, mode: B.Mode, value: String, fs: F.Fonts, width: U32, +u: F32, tail: D.Prims) -> D.Prims:
  text = address(mode,value,fs,width,u,tail,0.0)
  T.button(1,10.0,model,u,T.button(2,50.0,model,u,T.button(3,90.0,model,u,text)))

def visible(xs: List<&2,L.Box>, +lo: U32, +hi: U32) -> List<&2,L.Box>:
  match xs:
    case Nil{}:
      []
    case L.Box{i,t,+y,w,offset,+height} <> tail:
      +rest = visible(tail,lo,hi)
      Bool.pick(List<&2,L.Box>,((y < hi) && (y + height > lo) : U32),L.Box{i,t,y,w,offset,height} <> rest,rest)

def note(+s: String, fs: F.Fonts, +w: U32, +u: F32, +bg: D.Prims) -> D.Prims:
  F.Fonts{Font.Face{a,b,gs},f} = fs
  +width = U32.to_f32(w)
  panel = T.box(10.0,60.0,(width / u - 20.0 : F32),38.0,9.0,Web.Col{0.08,0.18,0.20,1.0},u,bg)
  text = Text.Text.run(s,gs,(14.0 * u : F32),(23.0 * u : F32),(84.0 * u : F32),
    1.0,1.0,1.0,1.0,(width - 20.0 * u : F32),(6.0 * u : F32),panel)
  Bool.pick(D.Prims,String.is_empty(s),bg,text)

type Frame is Data:
  Frame{image: Image, runs: List<&2,R.Run>}

def prepare(s: B.State, +u: U32, h: U32, old: List<&2,R.Run>) -> List<&2,R.Run>:
  B.State{B.Page{m,i,L.Layout{F.Page{x,len,lines},links,n},cache,pending},mode,cmd} = s
  +top = C.offset(m)
  WebPaint.cached(i,lines,top,(top + P.height(h,u) + 1 : U32),u,old)

def body(s: B.State, +u: U32, +w: U32, +h: U32, runs: List<&2,R.Run>) -> D.Prims:
  B.State{B.Page{+m,i,L.Layout{F.Page{x,len,lines},links,n},cache,pending},mode,cmd} = s
  +top = C.offset(m)
  +limit = (top + P.height(h,u) + 1 : U32)
  WebPaint.content(i,runs,m,top,limit,u,w,h,x,len,visible(links,top,limit))

def commands(+s: B.State, +fs: F.Fonts, +u: U32, +w: U32, h: U32, runs: List<&2,R.Run>) -> D.Prims:
  B.State{B.Page{m,i,l,r,p},+mode,c} = s
  +scale = U32.to_f32(u)
  content = note(message(mode),fs,w,scale,body(s,u,w,h,runs))
  bar(m,mode,Events.value(s),fs,w,scale,content)

def cells(fast: Bool, k: Nat, ps: D.Prims, w: U32, h: U32) -> D.Cells:
  match fast:
    case True{}: Bins.build(k,ps,w,h)
    case False{}: D.Bin.build(k,False{},False{},0,ps,0,0,w,h)

# Same full-frame bounds and parallel subdivision as Frame.show. Keep the
# pixel tree on the host for the bitmap overlay and native Window.frame.
def pixels(k: Nat, bins: D.Cells) -> Image:
  D.Frame.node(k,bins,True{},Pix{0},0,0,0,0,65536,65536,0,0,0,0,0,0,0,0)

def join(a: Image, b: Image, c: Image, d: Image) -> Image:
  match a b c d:
    case Pix{p} Pix{q} Pix{r} Pix{s}: D.Quad.end(p,q,r,s)
    case nw ne sw se: Qua{nw,ne,sw,se}

# A single square-cornered box can cross the tile horizontally. When
# every pixel centre is at least half a pixel inside its left and right
# edges, coverage depends only on y. Use Draw's own 2 x 2 samples for
# blending and repeat them across each row, including fractional edges.
def band_rows(n: Nat, +f: D.Filt, +x: U32, +y: U32) -> Image:
  match n:
    case 0n:
      D.Filt{k,r,g,b,dr,dg,db,ps} = f
      D.Tile.b2(ps,x,y,r,g,b,dr,dg,db)
    case 1n++m:
      +top = band_rows(m,f,x,y)
      +bottom = band_rows(m,f,x,(y + U32.shln(2,m) : U32))
      join(top,top,bottom,bottom)

def horizontal(f: D.Filt, x: U32) -> Bool:
  match f:
    case D.Filt{1,r,g,b,dr,dg,db,D.PBox{left,y,w,h,radius,red,green,blue,a,D.PNil{}}}:
      +half = (w * 0.5 : F32)
      +mid = (left + half : F32)
      +start = U32.to_f32(x)
      F32.is_eq(radius,0.0) && ((mid - (start + 0.5) - half <= 0.0 - 0.5)
        && (start + 15.5 - mid - half <= 0.0 - 0.5) : F32)
    case _: False{}

def filtered(wide: Bool, f: D.Filt, x: U32, y: U32) -> Image:
  match wide:
    case True{}: band_rows(3n,f,x,y)
    case False{}: D.Tile.fate(f,x,y)

# Same primitive filter as Draw.Tile.go, once per 16 px tile.
def tile(ps: D.Prims, +x: U32, +y: U32) -> Image:
  +l = U32.to_f32(x)
  +t = U32.to_f32(y)
  +f = D.Prims.pick(ps,False{},False{},l,t,(l + 16.0 : F32),(t + 16.0 : F32),
    (x + 1024 : U32),(y + 1024 : U32),0,0.0,0.0,0.0,0.0,0.0,0.0,D.PNil{})
  filtered(horizontal(f,x),f,x,y)

# A worker paints the sixteen tiles of one cell in order. Independent
# cells can still run in parallel.
def cell(+n: Nat, +ps: D.Prims, +x: U32, +y: U32) -> Image:
  match n:
    case 0n: tile(ps,x,y)
    case 1n+m:
      +step = U32.shln(16,m)
      +r = (x + step : U32)
      +b = (y + step : U32)
      Qua{cell(m,ps,x,y),cell(m,ps,r,y),cell(m,ps,x,b),cell(m,ps,r,b)}

# A full frame does not need to keep bins after their pixels are ready.
# Filter and paint each quadrant in the same branch, keeping the order
# and solid-colour shortcuts of Bins.node. Partial updates still need cells.
def streamed(+k: Nat, off: Bool, c: U32, ps: D.Prims, +x: U32, +y: U32, +w: U32, +h: U32) -> Image:
  match k off c:
    case _ True{} _: Pix{0}
    case 0n False{} 0:
      cell(2n,ps,x,y)
    case 1n+e False{} 0:
      +s = U32.shln(64,e)
      +r = (x + s : U32)
      +b = (y + s : U32)
      +q = Bins.partition(ps,x,y,s)
      +nw = Bins.quadrant(q,0)
      +ne = Bins.quadrant(q,1)
      +sw = Bins.quadrant(q,2)
      +se = Bins.quadrant(q,3)
      tl tr bl br = streamed(e,False{},D.Bin.cover(nw,x,y,s),nw,x,y,w,h)
        streamed(e,D.Bin.off(r,y,w,h),D.Bin.cover(ne,r,y,s),ne,r,y,w,h)
        streamed(e,D.Bin.off(x,b,w,h),D.Bin.cover(sw,x,b,s),sw,x,b,w,h)
        streamed(e,D.Bin.off(r,b,w,h),D.Bin.cover(se,r,b,s),se,r,b,w,h)
      Qua{tl,tr,bl,br}
    case _ False{} rgb: Pix{(rgb .&. 16777215 : U32)}

# Keep the top levels as references. Materialize only commands that
# overlap the current region before building the remaining small cells.
def area(+k: Nat, off: Bool, +index: Regions.Index, +x: U32, +y: U32, +w: U32, +h: U32) -> Image:
  match k off:
    case _ True{}: Pix{0}
    case 4n+e False{}:
      +s = U32.shln(512,e)
      +r = (x + s : U32)
      +b = (y + s : U32)
      tl tr bl br = area(3n+e,False{},index,x,y,w,h)
        area(3n+e,D.Bin.off(r,y,w,h),index,r,y,w,h)
        area(3n+e,D.Bin.off(x,b,w,h),index,x,b,w,h)
        area(3n+e,D.Bin.off(r,b,w,h),index,r,b,w,h)
      Qua{tl,tr,bl,br}
    case +depth False{}:
      +size = U32.shln(64,depth)
      +ps = Regions.region(index,x,y,size,w,h)
      streamed(depth,False{},D.Bin.cover(ps,x,y,size),ps,x,y,w,h)

def raster(fast: Bool, +k: Nat, ps: D.Prims, w: U32, h: U32) -> Image:
  match fast:
    case True{}: area(k,False{},Regions.build(ps),0,0,w,h)
    case False{}: pixels(k,cells(False{},k,ps,w,h))

def overlay(s: B.State, img: Image, +u: U32, +w: U32, +h: U32) -> Image:
  B.State{B.Page{m,i,l,r,p},mode,c} = s
  Photos.overlay(i,img,C.offset(m),P.height(h,u),u,6n+R.depth(w,h),w,h,Bool.not(String.is_empty(message(mode))))

def composite(+s: B.State, img: Image, +u: U32, +w: U32, +h: U32, runs: List<&2,R.Run>) -> Image:
  B.State{B.Page{m,paper,l,r,p},mode,c} = s
  top = (Bool.pick(U32,String.is_empty(message(mode)),L.bar(),98) * u : U32)
  overlay(s,Under.paint(paper,m,runs,img,u,w,h,top,h),u,w,h)

def indexed(s: B.State, +u: U32, w: U32, +h: U32, runs: List<&2,R.Run>) -> Regions.Index:
  B.State{B.Page{+m,i,L.Layout{F.Page{x,len,lines},links,n},cache,pending},mode,cmd} = s
  +top = C.offset(m)
  +limit = (top + P.height(h,u) + 1 : U32)
  WebPaint.indexed(i,runs,m,top,limit,u,w,h,x,len,visible(links,top,limit))

def page_image(fast: Bool, +s: B.State, +fs: F.Fonts, +u: U32, +w: U32, +h: U32, runs: List<&2,R.Run>) -> Image:
  match fast:
    case False{}: raster(False{},R.depth(w,h),commands(s,fs,u,w,h,runs),w,h)
    case True{}:
      B.State{B.Page{m,i,l,r,p},+mode,c} = s
      +scale = U32.to_f32(u)
      tail = note(message(mode),fs,w,scale,D.PNil{})
      header = bar(m,mode,Events.value(s),fs,w,scale,tail)
      area(R.depth(w,h),False{},Regions.over(header,indexed(s,u,w,h,runs)),0,0,w,h)

def document(+s: B.State, fs: F.Fonts, +u: U32, +w: U32, +h: U32, after: Bool, old: List<&2,R.Run>) -> Frame:
  +runs = prepare(s,u,h,old)
  img = page_image(after && U32.is_eq(u,2),s,fs,u,w,h,runs)
  Frame{composite(s,img,u,w,h,runs),runs}

def draw(+s: B.State, +fs: F.Fonts, +u: U32, +w: U32, +h: U32, after: Bool, old: List<&2,R.Run>) -> Frame:
  match s:
    case B.State{B.Page{m,i,l,r,pending},B.Loading{+url,d,j},c}:
      +scale = U32.to_f32(u)
      paper : D.Prims = D.PBox{0.0,0.0,U32.to_f32(w),U32.to_f32(h),0.0,0.986,0.982,0.962,1.0,D.PNil{}}
      content = note("Carregando…",fs,w,scale,paper)
      ps = bar(m,B.Loading{url,d,j},url,fs,w,scale,content)
      Frame{raster(after && U32.is_eq(u,2),R.depth(w,h),ps,w,h),[]}
    case state:
      document(state,fs,u,w,h,after,old)

# Only the toolbar's inputs matter here. Never carry it across an edit,
# navigation, button state change or a resize. Callers check the geometry.
def same_bar(a: B.State, b: B.State) -> Bool:
  match a b:
    case B.State{B.Page{C.Model{+x,i,j,q},p,l,r,t},B.Reading{},c} B.State{B.Page{C.Model{+y,k,m,z},u,f,g,h},B.Reading{},d}:
      U32.is_eq(i,k) && U32.is_eq(j,m) && U32.is_eq(W.flags(x),W.flags(y)) && Pages.same(H.route(x),H.route(y))
    case _ _: False{}

# Cut a horizontal seam at exactly 52 logical points. Reuse complete
# quadrants on either side and split only those crossing the seam.
def seam(n: Nat, old: Image, body: Image, +cut: U32, size: U32) -> Image:
  match n old body cut:
    case _ _ img 0: img
    case 1n++m Qua{+x,+y,c,d} Qua{p,q,+r,+s} _:
      +half = (size / 2 : U32)
      +above = (cut < half : U32)
      +next = (cut % half : U32)
      +a = seam(m,Blit.quadrants(Bool.pick(Image,above,x,c)),Blit.quadrants(Bool.pick(Image,above,p,r)),next,half)
      +b = seam(m,Blit.quadrants(Bool.pick(Image,above,y,d)),Blit.quadrants(Bool.pick(Image,above,q,s)),next,half)
      Bool.pick(Image,above,Qua{a,b,r,s},Qua{x,y,a,b})
    case _ img _ _: img

# The next body covers everything below the toolbar. Drop the old body
# before allocating its replacement, sharing whole quadrants above the cut.
def toolbar(old: Image, u: U32, +k: Nat) -> Image:
  seam(k,Blit.quadrants(old),Blit.quadrants(Pix{0}),(L.bar() * u : U32),U32.shln(1,k))

def body_image(u: U32, s: B.State, +w: U32, +h: U32, k: Nat, runs: List<&2,R.Run>) -> Image:
  match u:
    case 2: area(k,False{},indexed(s,2,w,h,runs),0,0,w,h)
    case scale: raster(False{},k,body(s,scale,w,h,runs),w,h)

def repaint(strip: Image, +s: B.State, +u: U32, +w: U32, +h: U32, +depth: Nat, prev: List<&2,R.Run>) -> Frame:
  +runs = prepare(s,u,h,prev)
  img = body_image(u,s,w,h,depth,runs)
  +k : Nat = 6n+depth
  Frame{seam(k,Blit.quadrants(strip),Blit.quadrants(composite(s,img,u,w,h,runs)),(L.bar() * u : U32),U32.shln(1,k)),runs}

def redraw(keep: Bool, old: Image, +s: B.State, fs: F.Fonts, +u: U32, +w: U32, +h: U32, after: Bool, prev: List<&2,R.Run>) -> Frame:
  match keep:
    case False{}: draw(s,fs,u,w,h,after,prev)
    case True{}:
      +depth = R.depth(w,h)
      repaint(toolbar(old,u,6n+depth),s,u,w,h,depth,prev)

# The edit text, selection and caret stay inside this band. Both scale
# factors round the last affected 16 px tile up to y = 48 pt.
def field(old: Image, +s: B.State, fs: F.Fonts, +u: U32, +w: U32, h: U32, runs: List<&2,R.Run>) -> Frame:
  B.State{p,mode,c} = s
  +depth = R.depth(w,h)
  ps = address(mode,Events.value(s),fs,w,U32.to_f32(u),D.PNil{},0.0)
  +bottom = (44 * u : U32)
  bins = cells(U32.is_eq(u,2),depth,ps,w,bottom)
  img = D.Frame.node(depth,bins,True{},old,0,0,(168 * u : U32),(8 * u : U32),w,bottom,0,0,0,0,0,0,0,0)
  Frame{img,runs}

# Simple edits keep both carets at the end, with the complete text in view.
# Selection, horizontal scrolling and cursor motion use the entire field.
def at_end(s: B.State) -> Bool:
  match s:
    case B.State{p,B.Editing{E.Edit{a,SNil{},False{}},err},c}: String.is_empty(String.drop(a,240n))
    case _: False{}

def shared(a: String, b: String, +gs: List<&2,Font.Glyph>, +x: F32, same: Bool) -> F32:
  match a b same:
    case SCon{+c,xs} SCon{d,ys} True{}:
      +eq = Char.is_eq(c,d)
      next = Text.Text.width(SCon{c,""},gs,14.0,x)
      shared(xs,ys,gs,Bool.pick(F32,eq,next,x),eq)
    case _ _ _: x

def extent(+value: String, gs: List<&2,Font.Glyph>) -> F32:
  Text.Text.width(Bool.pick(String,String.is_empty(value),placeholder(),value),gs,14.0,0.0)

# The band has only a few cells. Visit its tiles in order and filter the
# commands one cell at a time instead of dispatching parallel bin and tile
# jobs. Leave untouched subtrees in their original, possibly solid, form.
def branch(dirty: Bool, old: Image) -> Image:
  match dirty:
    case True{}: Blit.quadrants(old)
    case False{}: old

def field_cell(side: U32, ps: D.Prims, x: U32, y: U32) -> D.Prims:
  match side:
    case 64: D.Bin.rect(ps,x,y,64)
    case _: ps

def hit(x: U32, y: U32, side: U32, +u: U32, left: U32, right: U32) -> Bool:
  D.Bin.touch(x,y,side,left,(8 * u : U32),right,(44 * u : U32),0,0,0,0,0,0,0,0)

# Tile.go already merges the four pixels of a solid 2 x 2 square.
# Also fold solid 4, 8 and 16 px squares in the freshly painted tile.
# A flat leaf is exact only when all four children have the same colour.
def fold(n: Nat, tile: Image) -> Image:
  match n tile:
    case 1n++m Qua{a,b,c,d}:
      join(fold(m,a),fold(m,b),fold(m,c),fold(m,d))
    case _ img: img

def tiles(n: Nat, dirty: Bool, old: Image, ps: D.Prims, +x: U32, +y: U32, +u: U32, +l: U32, +r: U32) -> Image:
  match n dirty old:
    case _ False{} img: img
    case 0n True{} img: fold(3n,D.Tile.go(ps,x,y,img))
    case 1n++m True{} Qua{a,b,c,d}:
      +half = U32.shln(16,m)
      +xx = (x + half : U32)
      +yy = (y + half : U32)
      +cell = field_cell((half * 2 : U32),ps,x,y)
      +aa = hit(x,y,half,u,l,r)
      +bb = hit(xx,y,half,u,l,r)
      +cc = hit(x,yy,half,u,l,r)
      +dd = hit(xx,yy,half,u,l,r)
      tl = tiles(m,aa,branch(aa,a),cell,x,y,u,l,r)
      tr = tiles(m,bb,branch(bb,b),cell,xx,y,u,l,r)
      bl = tiles(m,cc,branch(cc,c),cell,x,yy,u,l,r)
      br = tiles(m,dd,branch(dd,d),cell,xx,yy,u,l,r)
      Qua{tl,tr,bl,br}
    case _ _ img: img

def patch(small: Bool, old: Image, +s: B.State, fs: F.Fonts, +u: U32, +w: U32, h: U32,
  runs: List<&2,R.Run>, start: F32, end: F32) -> Frame:
  match small:
    case False{}: field(old,s,fs,u,w,h,runs)
    case True{}:
      B.State{p,mode,c} = s
      +scale = U32.to_f32(u)
      # Leave two em on either side for glyph overhang and caret coverage.
      +l = F32.to_u32((F32.max(168.0,(179.0 + start - 28.0 : F32)) * scale : F32))
      r = U32.min(w,F32.to_u32(((179.0 + end + 29.0) * scale : F32)))
      edge = (U32.to_f32(((l / 16) * 16 : U32)) - 28.0 * scale : F32)
      ps = address(mode,Events.value(s),fs,w,scale,D.PNil{},edge)
      Frame{tiles(2n+R.depth(w,h),True{},Blit.quadrants(old),ps,0,0,u,l,r),runs}

def edit(+previous: B.State, old: Image, +s: B.State, +fs: F.Fonts, +u: U32, +w: U32, h: U32,
  runs: List<&2,R.Run>) -> Frame:
  F.Fonts{Font.Face{asc,desc,+gs},bold} = fs
  +a = String.take(Events.value(previous),240n)
  +b = String.take(Events.value(s),240n)
  +start = shared(a,b,gs,0.0,True{})
  +end = F32.max(extent(a,gs),extent(b,gs))
  fits = (end < U32.to_f32(w) / U32.to_f32(u) - 192.0 : F32)
  small = at_end(previous) && at_end(s) && fits && (end - start <= 192.0 : F32)
  patch(small,old,s,fs,u,w,h,runs,start,end)
