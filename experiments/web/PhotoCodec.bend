# Decoder process only. Check the header before allocating a pixel buffer.
import Base
import ./JpegBlocks.bend as Blocks
import ./Photo.bend as T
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
  Fit{w: U32, h: U32, x: U32, y: U32, dw: U32, dh: U32, pixels: Source, bg: U32}

def fit(+w: U32, +h: U32, bg: U32, img: Picture) -> Fit:
  Picture{+iw,+ih,px} = img
  +dw = U32.max(1,U32.min(w,(h * iw / U32.max(1,ih) : U32)))
  +dh = U32.max(1,U32.min(h,(w * ih / U32.max(1,iw) : U32)))
  Fit{iw,ih,((w - dw) / 2 : U32),((h - dh) / 2 : U32),dw,dh,choose((dw * dh > iw * ih : U32),iw,ih,px),bg}

def sample(f: Fit, x: U32, y: U32) -> Image:
  Fit{+w,+h,l,t,+dw,+dh,px,bg} = f
  sx = (((x - l) * 2 + 1) * w / (2 * dw) : U32)
  sy = (((y - t) * 2 + 1) * h / (2 * dh) : U32)
  Pix{matte(color(px,w,h,sx,sy),bg)}

def join(a: Image, b: Image, c: Image, d: Image) -> Image:
  match a b c d:
    case Pix{+w} Pix{+x} Pix{+y} Pix{+z}:
      Bool.pick(Image,U32.is_eq(w,x) && U32.is_eq(w,y) && U32.is_eq(w,z),Pix{w},Qua{Pix{w},Pix{x},Pix{y},Pix{z}})
    case i j k l: Qua{i,j,k,l}

def touches(f: Fit, +x: U32, +y: U32, +s: U32) -> Bool:
  Fit{w,h,+l,+t,dw,dh,px,bg} = f
  ((x < l + dw) && (y < t + dh) && (x + s > l) && (y + s > t) : U32)

def blank(f: Fit) -> Image:
  Fit{w,h,l,t,dw,dh,px,bg} = f
  Pix{bg}

def tile(n: Nat, +f: Fit, +x: U32, +y: U32, show: Bool) -> Image:
  match n show:
    case _ False{}: blank(f)
    case 0n True{}: sample(f,x,y)
    case 1n++d True{}:
      +s = U32.shln(1,d)
      +r = (x + s : U32)
      +b = (y + s : U32)
      join(tile(d,f,x,y,touches(f,x,y,s)),tile(d,f,r,y,touches(f,r,y,s)),
        tile(d,f,x,b,touches(f,x,b,s)),tile(d,f,r,b,touches(f,r,b,s)))

def output(+key: T.Asset, img: Picture) -> String:
  match key img:
    case _ Picture{0,h,p}: ""
    case T.Asset{url,w,h,bg} pic:
      T.pack(tile(T.side(key),fit(w,h,bg,pic),0,0,True{}),"")
