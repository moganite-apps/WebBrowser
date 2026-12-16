# Keep the native controls separate from document layout. Only visible glyph
# runs from the same page at the same width and scale may be reused.
import Base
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

def address(+mode: B.Mode, +value: String, +fs: F.Fonts, +width: U32, +u: F32, tail: D.Prims) -> D.Prims:
  F.Fonts{Font.Face{asc,desc,+gs},bold} = fs
  +w = U32.to_f32(width)
  +room = (w / u - 192.0 : F32)
  +focus = active(mode)
  +sel = selected(mode)
  +empty = String.is_empty(value)
  +left = before(mode,gs,room)
  +label = String.take(Bool.pick(String,empty,"Digite um endereço",field_text(mode,value,left)),240n)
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
  Text.Text.run(label,gs,(14.0 * u : F32),(179.0 * u : F32),(31.0 * u : F32),0.08,0.13,0.15,
    Bool.pick(F32,empty,0.58,1.0),(w - 22.0 * u : F32),(9.0 * u : F32),icon)

def bar(+model: C.Model, mode: B.Mode, value: String, fs: F.Fonts, width: U32, +u: F32, tail: D.Prims) -> D.Prims:
  text = address(mode,value,fs,width,u,tail)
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

def raster(fast: Bool, +k: Nat, ps: D.Prims, w: U32, h: U32) -> Image:
  pixels(k,cells(fast,k,ps,w,h))

def overlay(s: B.State, img: Image, +u: U32, +w: U32, +h: U32) -> Image:
  B.State{B.Page{m,i,l,r,p},mode,c} = s
  Photos.overlay(i,img,C.offset(m),P.height(h,u),u,6n+R.depth(w,h),w,h,Bool.not(String.is_empty(message(mode))))

def document(+s: B.State, fs: F.Fonts, +u: U32, +w: U32, +h: U32, after: Bool, old: List<&2,R.Run>) -> Frame:
  +runs = prepare(s,u,h,old)
  ps = commands(s,fs,u,w,h,runs)
  img = raster(after && U32.is_eq(u,2),R.depth(w,h),ps,w,h)
  Frame{overlay(s,img,u,w,h),runs}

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

def repaint(strip: Image, +s: B.State, +u: U32, +w: U32, +h: U32, +depth: Nat, prev: List<&2,R.Run>) -> Frame:
  +runs = prepare(s,u,h,prev)
  ps = body(s,u,w,h,runs)
  img = raster(U32.is_eq(u,2),depth,ps,w,h)
  +k : Nat = 6n+depth
  Frame{seam(k,Blit.quadrants(strip),Blit.quadrants(overlay(s,img,u,w,h)),(L.bar() * u : U32),U32.shln(1,k)),runs}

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
  ps = address(mode,Events.value(s),fs,w,U32.to_f32(u),D.PNil{})
  +bottom = (44 * u : U32)
  bins = cells(U32.is_eq(u,2),depth,ps,w,bottom)
  img = D.Frame.node(depth,bins,True{},old,0,0,(168 * u : U32),(8 * u : U32),w,bottom,0,0,0,0,0,0,0,0)
  Frame{img,runs}
