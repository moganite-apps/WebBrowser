# A pure wheel update leaves the document in place. Share subtrees of
# the previous frame only where both viewports see the same content.
import Base
import ./Underlay.bend as Under
import ./View.bend as V
import ./Blit.bend as Blit
import ./Gallery.bend as G
import ./Photo.bend as T
import ./PhotoPaint.bend as Photos
import ./WebLayout.bend as W
import ./WebPaint.bend as Paint
import ./Regions.bend as Regions
import ./Browser.bend as B
import ../navigation/Layout.bend as L
import ../navigation/Paint.bend as P
import ../navigation/History.bend as H
import ../navigation/Controls.bend as C
import ../reader/Flow.bend as F
import ../reader/Paint.bend as R
import ../../../UniiBots/native/window/Draw.bend as D

# Accumulate this flag as each event is consumed. Mixed batches
# may include navigation or edits even when the address is unchanged.
def wheel(only: Bool, e: Event) -> Bool:
  match e:
    case Scroll{x,y,dx,dy}: only
    case _: False{}

# Only lines entering or leaving the visible set can change their
# contribution inside the overlap. Check their actual 4 px masks, even
# for tall fonts or unusually tight line heights. Unknown shapes veto reuse.
def clear(ps: D.Prims, +dy: U32, +lo: U32, +hi: U32) -> Bool:
  match ps:
    case D.PNil{}: True{}
    case D.PBlk{x,y,a,b,c,d,r,g,blue,alpha,tail}:
      +pos = (y + dy : U32)
      ((pos >= hi) || (pos + 4 <= lo) : U32) && clear(tail,dy,lo,hi)
    case _: False{}

def check(common: Bool, ps: D.Prims, dy: U32, lo: U32, hi: U32) -> Bool:
  match common:
    case True{}: True{}
    case False{}: clear(ps,dy,lo,hi)

def safe(rows: List<&2,R.Run>, marks: List<&2,W.Mark>, +top: U32, +other: U32, +end: U32,
  +lo: U32, +hi: U32) -> Bool:
  match rows marks:
    case Nil{} Nil{}: True{}
    case R.Run{id,ink} <> tail W.Mark{+y,h,x,w,fg,l,i,b} <> rest:
      common = ((y < end) && (y + h > other) : U32)
      check(common,ink,((L.bar() + y - top) * 2 : U32),lo,hi)
        && safe(tail,rest,top,other,end,lo,hi)
    case _ _: False{}

# Coordinates are physical. Translation can be negative modulo 2^32.
# Reuse whole aligned subtrees, without retaining the old root.
type Band is Data:
  Band{old: Image, size: U32, offset: U32, lo: U32, hi: U32}

def copy(+n: Nat, aligned: Bool, +band: Band, +x: U32, +y: U32, +size: U32) -> Image:
  match n aligned band:
    case 1n++m False{} Band{old,full,delta,lo,hi}:
      +s = (size / 2 : U32)
      +r = (x + s : U32)
      +b = (y + s : U32)
      +ok = U32.is_zero((delta % s : U32))
      Qua{copy(m,ok,band,x,y,s),copy(m,ok,band,r,y,s),copy(m,ok,band,x,b,s),copy(m,ok,band,r,b,s)}
    case _ _ Band{old,+full,delta,lo,hi}: Blit.tile(12n,old,full,x,(y + delta : U32),size,U32.is_eq(full,size))

# Two solid squares give a horizontal boundary. Only one half crosses
# that boundary at each depth. Both columns share its exact image.
def stripe(n: Nat, +a: Image, +b: Image, +delta: U32, +half: U32, center: Bool) -> Image:
  match n center:
    case _ True{}: Qua{a,a,b,b}
    case 0n _: a
    case 1n+m False{}:
      +d = (delta % half : U32)
      +h = (half / 2 : U32)
      +mid = stripe(m,a,b,d,h,U32.is_eq(d,h))
      Bool.pick(Image,(delta < half : U32),Qua{a,a,mid,mid},Qua{mid,mid,b,b})

def solid(same: Bool, n: Nat, a: U32, b: U32, delta: U32, half: U32, center: Bool) -> Image:
  match same:
    case True{}: Pix{a}
    case False{}: stripe(n,Pix{a},Pix{b},delta,half,center)

def stack(first: Bool, a: Image, b: Image, c: Image, d: Image) -> Image:
  match first:
    case True{}: V.join(a,b,c,d)
    case False{}: V.join(c,d,a,b)

type Parts is Data:
  Four{nw: Image, ne: Image, sw: Image, se: Image}

def parts(img: Image) -> Parts:
  match img:
    case Pix{+p}: Four{Pix{p},Pix{p},Pix{p},Pix{p}}
    case Qua{a,b,c,d}: Four{a,b,c,d}

# For a quarter-square shift, two neighbouring output squares share one
# middle source square. Split it once and use both halves directly.
def quarter(a: Parts, b: Parts, c: Parts, x: Parts, y: Parts, z: Parts) -> Image:
  Four{a0,a1,a2,a3} = a
  Four{b0,b1,b2,b3} = b
  Four{c0,c1,c2,c3} = c
  Four{x0,x1,x2,x3} = x
  Four{y0,y1,y2,y3} = y
  Four{z0,z1,z2,z3} = z
  V.join(V.join(a2,a3,b0,b1),V.join(x2,x3,y0,y1),V.join(b2,b3,c0,c1),V.join(y2,y3,z0,z1))

def rows(n: Nat, a: Image, b: Image, +delta: U32, +half: U32, center: Bool) -> Image:
  match n a b delta half center:
    case k Pix{+p} Pix{+q} _ _ mid: solid(U32.is_eq(p,q),k,p,q,delta,half,mid)
    case _ Qua{p,q,r,s} Qua{t,u,v,w} _ _ True{}: V.join(r,s,t,u)
    case _ Qua{p,q,r,s} Qua{t,u,v,w} 2 4 False{}: quarter(parts(p),parts(r),parts(t),parts(q),parts(s),parts(u))
    case _ Qua{p,q,r,s} Qua{t,u,v,w} 6 4 False{}: quarter(parts(r),parts(t),parts(v),parts(s),parts(u),parts(w))
    case 1n++m Qua{p,q,+r,+s} Qua{+t,+u,v,w} _ _ False{}:
      +first = (delta < half : U32)
      +d = (delta % half : U32)
      +h = (half / 2 : U32)
      +mid = U32.is_eq(d,h)
      +l = Bool.pick(Image,first,r,v)
      +right = Bool.pick(Image,first,s,w)
      nw = rows(m,Bool.pick(Image,first,p,t),l,d,h,mid)
      ne = rows(m,Bool.pick(Image,first,q,u),right,d,h,mid)
      sw = rows(m,r,t,d,h,mid)
      se = rows(m,s,u,d,h,mid)
      stack(first,nw,ne,sw,se)
    # At most one solid neighbour needs expanding at each level.
    case 1n+m left right _ _ mid: rows(m,Blit.quadrants(left),Blit.quadrants(right),delta,half,mid)
    case 0n img _ _ _ _: img

def reuse(+n: Nat, aligned: Bool, +band: Band, +x: U32, y: U32, +size: U32) -> Image:
  match aligned band:
    case True{} Band{old,full,delta,lo,hi}:
      copy(n,U32.is_zero((delta % size : U32)),band,x,y,size)
    case False{} Band{+old,+full,delta,lo,hi}:
      # tile follows the containing square. The overlap guard keeps both
      # lookups inside the old frame, including for an upward scroll.
      +top = (y + delta : U32)
      +d = (top % size : U32)
      +h = (size / 2 : U32)
      a = Blit.tile(12n,old,full,x,top,size,False{})
      b = Blit.tile(12n,old,full,x,(top + size : U32),size,False{})
      rows(Nat.add(n,n),a,b,d,h,U32.is_eq(d,h))

def zone(b: Band, x: U32, +y: U32, +size: U32, w: U32, h: U32) -> U32:
  Band{old,full,delta,+lo,+hi} = b
  +bottom = (y + size : U32)
  inside = ((y >= lo) && (bottom <= hi) : U32)
  outside = ((bottom <= lo) || (y >= hi) : U32)
  Bool.pick(U32,D.Bin.off(x,y,w,h),0,Bool.pick(U32,inside,1,Bool.pick(U32,outside,2,3)))

def edge(b: Band, x: U32, +y: U32, +size: U32, w: U32, h: U32) -> U32:
  Bool.pick(U32,(y + size <= L.bar() * 2 : U32),0,zone(b,x,y,size,w,h))

# One region lookup for a whole boundary cell. Only split the part
# crossing the overlap, toolbar or bottom edge, down to 16 px tiles.
def border(+k: Nat, code: U32, +band: Band, +ps: D.Prims, +x: U32, +y: U32, +w: U32, +h: U32) -> Image:
  match k code:
    case _ 0: Pix{0}
    case _ 1:
      Band{old,full,delta,lo,hi} = band
      reuse(4n+k,U32.is_zero((delta % 16 : U32)),band,x,y,U32.shln(16,k))
    case 0n _: V.tile(ps,x,y)
    case 1n++m _:
      +s = U32.shln(16,m)
      +r = (x + s : U32)
      +b = (y + s : U32)
      nw = border(m,edge(band,x,y,s,w,h),band,ps,x,y,w,h)
      ne = border(m,edge(band,r,y,s,w,h),band,ps,r,y,w,h)
      sw = border(m,edge(band,x,b,s,w,h),band,ps,x,b,w,h)
      se = border(m,edge(band,r,b,s,w,h),band,ps,r,b,w,h)
      V.join(nw,ne,sw,se)

def render(+k: Nat, code: U32, +band: Band, +idx: Regions.Index, +x: U32, +y: U32, +w: U32, +h: U32) -> Image:
  match k code:
    case _ 0: Pix{0}
    case _ 1:
      Band{old,full,delta,lo,hi} = band
      +s = U32.shln(64,k)
      reuse(6n+k,U32.is_zero((delta % 16 : U32)),band,x,y,s)
    # A 128 px boundary square can still contain a full row of reusable
    # 64 px cells. The toolbar replaces the entire first physical row.
    case 1n++m 3:
      +s = U32.shln(64,m)
      +r = (x + s : U32)
      +b = (y + s : U32)
      nw ne sw se = render(m,edge(band,x,y,s,w,h),band,idx,x,y,w,h)
        render(m,edge(band,r,y,s,w,h),band,idx,r,y,w,h)
        render(m,edge(band,x,b,s,w,h),band,idx,x,b,w,h)
        render(m,edge(band,r,b,s,w,h),band,idx,r,b,w,h)
      Qua{nw,ne,sw,se}
    case 0n _: border(2n,3,band,Regions.region(idx,x,y,64,w,h),x,y,w,h)
    case _ _: V.area(k,False{},idx,x,y,w,h)

# Be conservative at the edges. Keep the original ink for a whole
# boundary cell even when some of its smaller tiles can be reused.
def exposed(band: Band, idx: Regions.Index) -> Regions.Index:
  Band{old,size,delta,lo,hi} = band
  Regions.edges(idx,((lo + 63) / 64 * 64 : U32),(hi / 64 * 64 : U32))

def paint(ok: Bool, +band: Band, s: B.State, runs: List<&2,R.Run>, +k: Nat, +w: U32, +h: U32) -> Image:
  match ok:
    case True{}: render(k,3,band,exposed(band,V.indexed(s,2,w,h,runs)),0,0,w,h)
    case False{}: V.body_image(2,s,w,h,k,runs)

# Photo tiles only share a subtree on an exact tile boundary. Keep
# smaller jobs on one worker so adjacent bitmap pixels stay together.
def photo_zone(b: Band, x: U32, y: U32, +size: U32, w: U32, h: U32) -> U32:
  +code = zone(b,x,y,size,w,h)
  Bool.pick(U32,U32.is_eq(code,3) && (size <= 512 : U32),4,code)

def pictures(+k: Nat, code: U32, +band: Band, +idx: Regions.Index, +x: U32, +y: U32, +w: U32, +h: U32) -> Image:
  match k code:
    case _ 0: Pix{0}
    case _ 1:
      Band{old,full,delta,lo,hi} = band
      +s = U32.shln(64,k)
      reuse(6n+k,U32.is_zero((delta % s : U32)),band,x,y,s)
    case 2n++m 4:
      +s = U32.shln(128,m)
      +r = (x + s : U32)
      +b = (y + s : U32)
      Qua{pictures(1n+m,photo_zone(band,x,y,s,w,h),band,idx,x,y,w,h),
        pictures(1n+m,photo_zone(band,r,y,s,w,h),band,idx,r,y,w,h),
        pictures(1n+m,photo_zone(band,x,b,s,w,h),band,idx,x,b,w,h),
        pictures(1n+m,photo_zone(band,r,b,s,w,h),band,idx,r,b,w,h)}
    case 2n++m 3:
      +s = U32.shln(128,m)
      +r = (x + s : U32)
      +b = (y + s : U32)
      nw ne sw se = pictures(1n+m,photo_zone(band,x,y,s,w,h),band,idx,x,y,w,h)
        pictures(1n+m,photo_zone(band,r,y,s,w,h),band,idx,r,y,w,h)
        pictures(1n+m,photo_zone(band,x,b,s,w,h),band,idx,x,b,w,h)
        pictures(1n+m,photo_zone(band,r,b,s,w,h),band,idx,r,b,w,h)
      Qua{nw,ne,sw,se}
    case _ _: V.area(k,False{},idx,x,y,w,h)

def photo_paint(ok: Bool, +band: Band, +s: B.State, +runs: List<&2,R.Run>, +k: Nat, +w: U32, +h: U32) -> Image:
  match ok:
    case True{}:
      Band{old,size,delta,+lo,+hi} = band
      B.State{B.Page{+m,+paper,l,r,u},mode,cmd} = s
      img = pictures(k,3,band,V.indexed(s,2,w,h,runs),0,0,w,h)
      above = Under.paint(paper,m,runs,img,2,w,h,(L.bar() * 2 : U32),lo)
      both = Under.paint(paper,m,runs,above,2,w,h,hi,h)
      Photos.edges(paper,both,C.offset(m),size,w,h,lo,hi)
    case False{}: V.composite(s,V.body_image(2,s,w,h,k,runs),2,w,h,runs)

# One small icon is at most as large as a 128 px cell at 2x. Keep the text
# traversal for those pages and composite the icon over it. A cached
# bitmap outside the viewport has no work at all in the new frame.
type Coverage is Data:
  TextOnly{}
  Icon{}
  Backdrops{}
  Gallery{}

def coverage(slots: List<&2,T.Slot>) -> Coverage:
  match slots:
    case Nil{}: TextOnly{}
    case T.Slot{T.Asset{url,w,h,c},x,y} <> Nil{}:
      Bool.pick(Coverage,((w <= 64) && (h <= 64) : U32),Icon{},Gallery{})
    case _: Gallery{}

# A background lives under the glyphs. Reuse the same 16 px boundary
# tiles as the text instead of repainting the whole photo boundary cell.
def kind(images: List<&2,T.Slot>, shown: List<&2,T.Slot>) -> Coverage:
  match images shown:
    case _ Nil{}: TextOnly{}
    case Nil{} _: Backdrops{}
    case _ xs: coverage(xs)

def visible(s: B.State, height: U32) -> Coverage:
  match s:
    case B.State{B.Page{m,W.Paper{d,+c,G.State{entry <> rest,j,v}},l,r,u},mode,cmd}:
      +top = C.offset(m)
      kind(W.photos(c),G.visible(W.slots(c),top,(top + P.height(height,2) : U32)))
    case _: TextOnly{}

def backdrops(ok: Bool, +band: Band, +s: B.State, +runs: List<&2,R.Run>, k: Nat, +w: U32, +h: U32) -> Image:
  match ok:
    case True{}:
      Band{old,size,delta,lo,hi} = band
      B.State{B.Page{+m,+paper,l,r,u},mode,cmd} = s
      body = paint(True{},band,s,runs,k,w,h)
      first = ((lo + 15) / 16 * 16 : U32)
      last = (hi / 16 * 16 : U32)
      a = Under.paint(paper,m,runs,body,2,w,h,(L.bar() * 2 : U32),first)
      Under.paint(paper,m,runs,a,2,w,h,last,h)
    case False{}: V.composite(s,V.body_image(2,s,w,h,k,runs),2,w,h,runs)

def finish(photos: Coverage, +s: B.State, stable: Bool, +old: Image, delta: U32, lo: U32, hi: U32, +size: U32,
  +runs: List<&2,R.Run>, +k: Nat, +w: U32, +h: U32) -> V.Frame:
  match photos:
    case Gallery{}:
      # The boundary cells repaint down to 128 px. Clip the photo
      # overlay to those same cells, including partial overlaps.
      first = ((lo + 127) / 128 * 128 : U32)
      last = (hi / 128 * 128 : U32)
      band : Band = Band{old,size,delta,first,last}
      strip = V.toolbar(old,2,6n+k)
      img = photo_paint(stable,band,s,runs,k,w,h)
      V.Frame{V.seam(6n+k,Blit.quadrants(strip),Blit.quadrants(img),(L.bar() * 2 : U32),size),runs}
    case Backdrops{}:
      band : Band = Band{old,size,delta,lo,hi}
      img = backdrops(stable,band,s,runs,k,w,h)
      V.Frame{V.seam(6n+k,Blit.quadrants(old),Blit.quadrants(img),(L.bar() * 2 : U32),size),runs}
    case Icon{}:
      band : Band = Band{old,size,delta,lo,hi}
      body = paint(stable,band,s,runs,k,w,h)
      img = V.composite(s,body,2,w,h,runs)
      V.Frame{V.seam(6n+k,Blit.quadrants(old),Blit.quadrants(img),(L.bar() * 2 : U32),size),runs}
    case TextOnly{}:
      band : Band = Band{old,size,delta,lo,hi}
      img = paint(stable,band,s,runs,k,w,h)
      V.Frame{V.seam(6n+k,Blit.quadrants(old),Blit.quadrants(img),(L.bar() * 2 : U32),size),runs}

def shifted(+s: B.State, +old: Image, +prev: List<&2,R.Run>, +marks: List<&2,W.Mark>,
  +a: U32, +b: U32, +w: U32, +h: U32) -> V.Frame:
  +k = R.depth(w,h)
  +size = U32.shln(64,k)
  +runs = V.prepare(s,2,h,prev)
  +len = (P.height(h,2) + 1 : U32)
  # Leave space for the decoration at the edge of a clipped line.
  +lo = (L.bar() * 2 + 16 + W.sub(a,b) * 2 : U32)
  +hi = (h - 16 - W.sub(b,a) * 2 : U32)
  +l = (lo + 1024 : U32)
  +r = (hi + 1024 : U32)
  stable = safe(prev,Paint.within(marks,a,(a + len : U32)),b,b,(b + len : U32),l,r)
    && safe(runs,Paint.within(marks,b,(b + len : U32)),b,a,(a + len : U32),l,r)
  finish(visible(s,h),s,stable,old,((b - a) * 2 : U32),lo,hi,size,runs,k,w,h)

def choose(ok: Bool, old: Image, s: B.State, marks: List<&2,W.Mark>, a: U32, b: U32,
  +w: U32, +h: U32, runs: List<&2,R.Run>) -> V.Frame:
  match ok:
    case True{}: shifted(s,old,runs,marks,a,b,w,h)
    case False{}:
      +depth = R.depth(w,h)
      V.repaint(V.toolbar(old,2,6n+depth),s,2,w,h,depth,runs)

# Callers verify unchanged geometry, route and toolbar. A gallery scan
# can finish without changing any pixels. A new bitmap invalidates the
# overlap even if it arrived in the same batch as the wheel event.
def draw(scroll: Bool, keep: Bool, before: B.State, old: Image, +s: B.State, fs: F.Fonts, u: U32, +w: U32,
  +h: U32, after: Bool, runs: List<&2,R.Run>) -> V.Frame:
  match scroll keep before s u after:
    case True{} True{} B.State{B.Page{+p,i,j,k,v},B.Reading{},c} B.State{B.Page{+q,W.Paper{d,W.Styled{z,marks,f,slots},g},l,r,update},B.Reading{},cmd} 2 True{}:
      +a = C.offset(p)
      +b = C.offset(q)
      +delta = ((U32.max(a,b) - U32.min(a,b)) * 2 : U32)
      same = U32.is_eq(H.focus(C.history(p)),H.focus(C.history(q)))
      photos = U32.is_eq(G.version(W.gallery(i)),G.version(g))
      ok = same && photos && V.same_update(v,update) && ((delta > 0) && (delta + 320 < h) : U32)
      choose(ok,old,s,marks,a,b,w,h,runs)
    case _ retain _ page scale fast: V.redraw(retain,old,page,fs,scale,w,h,fast,runs)
