# Decoder process only. Check the header before allocating a pixel buffer.
import Base
import ./JpegBlocks.bend as Blocks
import ./Photo.bend as T
import ./Aspect.bend as A
import gralha-png-decode@0.1.0.1/png.bend as P
import gralha-jpeg-decode@0.1.0.1/jpeg.bend as J
import gralha-image@0.1.0.1/image.bend as I
import gralha-bytes@0.1.0.1/bytes.bend as B
import bend-kit-bytes@0.3.3.3/bytes.bend as Bytes

# The HTTP client and the decoder both pack little-endian words.
def tree(a: Array<U32>) -> B.ByteTree:
  match a:
    case ALeaf{w}: B.ByteWord{w}
    case ANode{x,y}: B.ByteNode{tree(x),tree(y)}

def buffer(b: Bytes.Bytes) -> B.Bytes:
  Bytes.Bytes{+n,a} = b
  B.Bytes{tree(a),n,(4 * U32.shln(1,Bytes.depth(Bytes.words(n))) : U32)}

def budget(+w: U32, +h: U32) -> Bool:
  ((w > 0) && (h > 0) && (w <= 1024) && (h <= 1024) && (w * h <= 262144) : U32)

def jpeg_size(+src: B.Bytes, +at: U32) -> Bool:
  budget(B.bytes.be(src,(at + 5 : U32),2n,0),B.bytes.be(src,(at + 3 : U32),2n,0))

def frame(n: Nat, +src: B.Bytes, marker: J.JPEGMarker) -> Bool:
  match n marker:
    case 1n+d J.JPEGMarker{192,pos,True{}}: jpeg_size(src,pos)
    case 1n+d J.JPEGMarker{193,pos,True{}}: jpeg_size(src,pos)
    case 1n+d J.JPEGMarker{194,pos,True{}}: jpeg_size(src,pos)
    case 1n+d J.JPEGMarker{218,pos,v}: False{}
    case 1n+d J.JPEGMarker{217,pos,v}: False{}
    case 1n+d J.JPEGMarker{tag,+pos,True{}}:
      +size = B.bytes.be(src,pos,2n,0)
      end = (pos + size : U32)
      (size >= 2 : U32) && frame(d,src,J.jpeg.marker(src,end))
    case _ _: False{}

type Source is Data:
  Raster{side: U32, pixels: I.Pixels}
  Planes{hm: U32, vm: U32, channels: List<&2,J.JPEGComponent>, adobe: U32}

type Picture is Data:
  Picture{width: U32, height: U32, pixels: Source}

def raster(img: I.Picture) -> Picture:
  I.Picture{w,h,d,px} = img
  Picture{w,h,Raster{U32.shln(1,d),px}}

def valid(f: J.JPEGFrame) -> Bool:
  J.JPEGFrame{w,h,hm,vm,p,cs,q,hs,r,a,v} = f
  v && budget(w,h) && J.jpeg.components.complete(cs)

def planes(f: J.JPEGFrame, channels: List<&2,J.JPEGComponent>) -> Picture:
  J.JPEGFrame{w,h,hm,vm,p,cs,q,hs,r,+a,v} = f
  adobe = Bool.pick(U32,U32.is_eq(a,255) && J.jpeg.rgb.ids(cs),0,a)
  Picture{w,h,Planes{hm,vm,channels,adobe}}

def jpeg(ok: Bool, +f: J.JPEGFrame) -> Picture:
  match ok:
    case False{}: raster(I.picture.blank())
    case True{}:
      J.JPEGFrame{w,h,hm,vm,p,cs,q,hs,r,a,v} = f
      planes(f,Blocks.components(cs,q))

def checked(ok: Bool, png: Bool, src: B.Bytes) -> Picture:
  match ok png:
    case False{} _: raster(I.picture.blank())
    case True{} True{}: raster(P.png.decode(src))
    case True{} False{}:
      +f = J.jpeg.info(src)
      jpeg(valid(f),f)

def decode(mime: String, +src: B.Bytes) -> Picture:
  match mime:
    case "image/png":
      ok = budget(B.bytes.be(src,16,4n,0),B.bytes.be(src,20,4n,0))
      checked(ok,True{},src)
    case "image/jpeg":
      ok = U32.is_eq(B.bytes.be(src,0,2n,0),65496) && frame(128n,src,J.jpeg.marker(src,2))
      checked(ok,False{},src)
    case _: raster(I.picture.blank())

# Downscaling needs only the source samples the renderer will actually use.
# When enlarging, convert each input pixel once so a tiny icon cannot trigger
# tens of thousands of repeated chroma interpolations.
def choose(expand: Bool, +w: U32, +h: U32, src: Source) -> Source:
  match expand src:
    case True{} Planes{hm,vm,cs,a}:
      +d = I.picture.depth(U32.max(w,h),1,0n)
      Raster{U32.shln(1,d),J.jpeg.paint(U32.to_nat((w * h : U32)),0,w,h,hm,vm,cs,a,d,I.Flat{I.clear()})}
    case _ other: other

def color(src: Source, w: U32, h: U32, x: U32, y: U32) -> I.Color:
  match src:
    case Raster{s,px}: I.pixels.get(px,s,x,y)
    case Planes{hm,vm,cs,a}: J.jpeg.color(J.jpeg.sample.channels(cs,w,h,hm,vm,x,y),a)

def byte(x: F32, remain: F32, b: U32) -> U32:
  F32.to_u32(F32.clamp((255.0 * x + remain * U32.to_f32((b .&. 255 : U32)) + 0.5 : F32),0.0,255.0))

def matte(c: I.Color, +bg: U32) -> U32:
  I.Color{r,g,b,a} = c
  +m = (1.0 - a : F32)
  (byte(r,m,(bg >> 16n : U32)) * 65536 + byte(g,m,(bg >> 8n : U32)) * 256 + byte(b,m,bg) : U32)

type Fit is Data:
  Fit{w: U32, h: U32, x: U32, y: U32, dw: U32, dh: U32, pixels: Source, bg: U32,
    left: U32, top: U32, right: U32, bottom: U32}

def fit(+w: U32, +h: U32, bg: U32, img: Picture) -> Fit:
  Picture{+iw,+ih,px} = img
  +dw = U32.max(1,U32.min(w,(h * iw / U32.max(1,ih) : U32)))
  +dh = U32.max(1,U32.min(h,(w * ih / U32.max(1,iw) : U32)))
  +l = ((w - dw) / 2 : U32)
  +t = ((h - dh) / 2 : U32)
  Fit{iw,ih,l,t,dw,dh,choose((dw * dh > iw * ih : U32),iw,ih,px),bg,l,t,(l + dw : U32),(t + dh : U32)}

# The origin may be negative. Store its translation modulo 2^32 for
# sampling, but do intersection tests only against clipped coordinates.
def start(v: F32) -> U32:
  F32.to_u32(F32.max(0.0,v))

def region(rect: A.Rect, +key: T.Asset, +iw: U32, +ih: U32, px: Source) -> Fit:
  A.Rect{x,y,+w,+h} = rect
  +a = F32.floor((x + 0.5 : F32))
  +b = F32.floor((y + 0.5 : F32))
  +l = U32.min(T.width(key),start(a))
  +t = U32.min(T.height(key),start(b))
  +r = U32.min(T.width(key),start((a + w : F32)))
  +end = U32.min(T.height(key),start((b + h : F32)))
  dx = (start(a) - start((0.0 - a : F32)) : U32)
  dy = (start(b) - start((0.0 - b : F32)) : U32)
  expand = ((r - l) * (end - t) > iw * ih : U32)
  Fit{iw,ih,dx,dy,F32.to_u32(w),F32.to_u32(h),choose(expand,iw,ih,px),T.matte(key),l,t,r,end}

def proportional(+key: T.Asset, pic: Picture) -> Fit:
  Picture{+iw,+ih,px} = pic
  area = A.place(key,U32.to_f32(iw),U32.to_f32(ih),True{})
  region(area,key,iw,ih,px)

def sample(f: Fit, x: U32, y: U32) -> Image:
  Fit{+w,+h,l,t,+dw,+dh,px,bg,a,b,r,end} = f
  sx = (((x - l) * 2 + 1) * w / (2 * dw) : U32)
  sy = (((y - t) * 2 + 1) * h / (2 * dh) : U32)
  Pix{matte(color(px,w,h,sx,sy),bg)}

def touches(f: Fit, +x: U32, +y: U32, +s: U32) -> Bool:
  Fit{w,h,dx,dy,dw,dh,px,bg,l,t,r,end} = f
  ((x < r) && (y < end) && (x + s > l) && (y + s > t) : U32)

def blank(f: Fit) -> Image:
  Fit{w,h,l,t,dw,dh,px,bg,a,b,r,end} = f
  Pix{bg}

def tile(n: Nat, +f: Fit, +x: U32, +y: U32, show: Bool) -> Image:
  match n show:
    case _ False{}: blank(f)
    case 0n True{}: sample(f,x,y)
    case 1n++d True{}:
      +s = U32.shln(1,d)
      +r = (x + s : U32)
      +b = (y + s : U32)
      T.join(tile(d,f,x,y,touches(f,x,y,s)),tile(d,f,r,y,touches(f,r,y,s)),
        tile(d,f,x,b,touches(f,x,b,s)),tile(d,f,r,b,touches(f,r,b,s)))

def output(+key: T.Asset, img: Picture) -> String:
  match key img:
    case _ Picture{0,h,p}: ""
    case _ Picture{w,0,p}: ""
    case T.Asset{url,w,h,bg} pic:
      T.pack(tile(T.side(key),fit(w,h,bg,pic),0,0,True{}),"")
    case T.Fitted{url,w,h,bg,mode,x,y,em} pic:
      +f = proportional(key,pic)
      T.pack(tile(T.side(key),f,0,0,touches(f,0,0,U32.max(w,h))),"")
