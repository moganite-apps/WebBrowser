# Exercise scroll in both directions against a fresh independent render.
# Fractional rows, jumps and non-wheel batches must remain lossless.
import Base
import ./Regions.bend as Regions
import ../navigation/Mobile.bend as Pixel
import ./Scroll.bend as S
import ./View.bend as V
import ./Browser.bend as B
import ./ImageCheck.bend as I
import ./BrowseCheck.bend as T
import ./StyleBench.bend as Bench
import ../navigation/Paint.bend as P
import ../reader/Paint.bend as R
import ../reader/Flow.bend as F
import ../redraw/Check.bend as Q
import ../../../UniiBots/native/window/Draw.bend as D

def cycle(steps: List<&2,F32>, +s: B.State, frame: V.Frame, +cfg: B.Config, +fs: F.Fonts,
  +w: U32, +h: U32, +u: U32) -> IO(Unit):
  match steps frame:
    case Nil{} _: IO.pure(Unit,Unit{})
    case dy <> tail V.Frame{img,runs}:
      do IO<Unit>:
        +next : B.State <- B.control(T.page(s),Scroll{120.0,170.0,0.0,dy},cfg,False{})
        +got : V.Frame <- IO.pure(V.Frame,S.draw(True{},V.same_bar(s,next),s,img,next,fs,u,w,h,True{},runs))
        ref : Image <- IO.pure(Image,T.pixels(V.draw(next,fs,u,w,h,False{},[])))
        Q.assert(U32.is_zero(Q.diff(6n+R.depth(w,h),T.pixels(got),ref,0,0,w,h)),"scrolled pixels differ")
        cycle(tail,next,got,cfg,fs,w,h,u)

def path(n: Nat, +dy: F32, rest: List<&2,F32>) -> List<&2,F32>:
  match n:
    case 0n: rest
    case 1n+m: dy <> path(m,dy,rest)

def sample(html: String, +fs: F.Fonts, +w: U32, +h: U32, +u: U32, deltas: List<&2,F32>) -> IO(Unit):
  +cfg : B.Config = B.Config{"",fs,(w / u : U32),P.height(h,u),u}
  +s = I.open(html,cfg)
  cycle(deltas,s,V.draw(s,fs,u,w,h,False{},[]),cfg,fs,w,h,u)

# With a 120..1090 pixel overlap, the first and last partial cells
# still repaint. Keep a mask if even one of its four rows escapes.
def edge_mask(y: U32, dy: U32) -> Regions.Index:
  ink : D.Prims = D.PBlk{1024,(1024 + y : U32),1,1,1,1,0.0,0.0,0.0,1.0,D.PNil{}}
  idx = Regions.layer(ink,Regions.At{0,dy,0},Regions.End{})
  S.exposed(S.Band{Pix{0},2048,14,120,1090},idx)

def empty(idx: Regions.Index) -> Bool:
  match idx:
    case Regions.End{}: True{}
    case _: False{}

def bounds() -> Bool:
  box : D.Prims = D.PBox{0.0,128.0,64.0,8.0,0.0,0.0,0.0,0.0,1.0,D.PNil{}}
  Bool.not(empty(edge_mask(120,7))) && empty(edge_mask(121,7))
    && empty(edge_mask(1084,0)) && Bool.not(empty(edge_mask(1085,0)))
    && Bool.not(Regions.enclosed(box,128,1088))

# The source is solid above and below a seam. Probe both sides of
# every possible cut through a 64 px tile, including odd displacements.
def stripes(n: Nat) -> Bool:
  match n:
    case 0n: True{}
    case 1n++k:
      +d = (1 + U32.from_nat(k) : U32)
      src : Image = Qua{Pix{1},Pix{1},Pix{2},Pix{2}}
      +out = S.reuse(6n,False{},S.Band{src,128,d,0,64},0,0,64)
      +cut = (64 - d : U32)
      U32.is_eq(Pixel.pixel(6n,out,0,(cut - 1 : U32)),1)
        && U32.is_eq(Pixel.pixel(6n,out,63,(cut - 1 : U32)),1)
        && U32.is_eq(Pixel.pixel(6n,out,0,cut),2) && U32.is_eq(Pixel.pixel(6n,out,63,cut),2)
        && stripes(k)

# Each position has its own colour. Check every pixel of an 8 px
# square cut from two adjacent squares, including both quarter shifts.
def pattern(n: Nat, +x: U32, +y: U32) -> Image:
  match n:
    case 0n: Pix{(y * 16 + x : U32)}
    case 1n++m:
      +s = U32.shln(1,m)
      +r = (x + s : U32)
      +b = (y + s : U32)
      Qua{pattern(m,x,y),pattern(m,r,y),pattern(m,x,b),pattern(m,r,b)}

def cuts(n: Nat, +src: Image) -> Bool:
  match n:
    case 0n: True{}
    case 1n++m:
      +d = (1 + U32.from_nat(m) : U32)
      tile = S.reuse(3n,False{},S.Band{src,16,d,0,8},0,0,8)
      U32.is_zero(Q.diff(3n,tile,pattern(3n,0,d),0,0,8,8)) && cuts(m,src)

# Compare all 256 pixels with the unmodified rasterizer. Sweep the top
# and bottom cuts, including subpixel coverage and a vertical gradient.
def same_tile(+ps: D.Prims) -> Bool:
  U32.is_zero(Q.diff(4n,V.tile(ps,32,96),D.Tile.go(ps,32,96,Pix{0}),0,0,16,16))

def bands(n: Nat, +bg: D.Prims) -> Bool:
  match n:
    case 0n: True{}
    case 1n++m:
      +y = (96.0 + U32.to_f32(U32.from_nat(m)) * 0.25 : F32)
      same_tile(D.PBox{16.0,y,80.0,48.0,0.0,0.92,0.94,0.95,1.0,bg})
        && same_tile(D.PBox{32.0,80.0,16.0,(y - 80.0 : F32),0.0,0.0,0.7,0.3,0.6,bg})
        && same_tile(D.PBox{31.0,y,18.0,1.25,0.0,1.0,0.0,0.1,0.75,bg})
        && bands(m,bg)

def backdrops() -> Bool:
  +paper : D.Prims = D.PBox{0.0,0.0,128.0,128.0,0.0,1.0,1.0,1.0,1.0,D.PNil{}}
  +bar : D.Prims = D.PBox{16.0,104.0,80.0,48.0,0.0,0.92,0.94,0.95,1.0,paper}
  grad : D.Prims = D.PGrd{0.0,0.0,128.0,128.0,0.0,0.0,0.4,0.1,0.003,0.002,0.001,D.PNil{}}
  bands(65n,paper) && bands(65n,grad)
    && same_tile(D.PBox{32.25,100.0,32.0,8.0,0.0,0.0,0.7,0.3,1.0,paper})
    && same_tile(D.PBox{16.0,100.0,31.75,8.0,0.0,0.0,0.7,0.3,1.0,paper})
    && same_tile(D.PBox{32.0,100.0,16.0,8.0,3.0,0.0,0.7,0.3,1.0,paper})
    && same_tile(D.PBox{34.0,102.0,6.0,5.0,0.0,0.0,0.6,0.3,0.9,bar})
    && same_tile(D.PBlk{1062,1127,4294967295,0,65535,255,0.1,0.2,0.3,1.0,bar})

def main() -> IO(Unit):
  do IO<Unit>:
    +fs : F.Fonts <- F.prepared("build/reader/")
    Q.assert(backdrops(),"horizontal fill or fallback differs from Draw")
    IO.print("PASS 395 background tiles against Draw, including subpixel cuts, text and rounded corners")
    Q.assert(cuts(7n,pattern(4n,0,0)),"shifted image pattern")
    Q.assert(bounds(),"edge mask or box margin")
    Q.assert(stripes(63n),"solid seam")
    IO.print("PASS partial cells, translated masks and all 63 stripe boundaries")
    +loop : List<&2,F32> = path(16n,(0.0 - 128.0 : F32),path(16n,128.0,[]))
    +moves : List<&2,F32> = [(0.0 - 128.0 : F32),16.0,48.0,(0.0 - 32.0 : F32),14.0,1.5,(0.0 - 96.0 : F32),
      (0.0 - 720.0 : F32),128.0,256.0,512.0]
    +wheel : Event = Scroll{10.0,20.0,0.0,16.0}
    Q.assert(S.wheel(True{},wheel) && Bool.not(S.wheel(S.wheel(True{},Key{9,True{}}),wheel)),"mixed batch")
    +mask : D.Prims = D.PBlk{1024,1024,1,1,1,1,0.0,0.0,0.0,1.0,D.PNil{}}
    Q.assert(S.clear(mask,100,1128,1152) && Bool.not(S.clear(mask,101,1128,1152)),"overhanging mask")
    +short : List<&2,F32> = path(16n,(0.0 - 14.0 : F32),path(16n,14.0,[]))
    +mixed : List<&2,F32> = [(0.0 - 48.0 : F32),(0.0 - 2.0 : F32),(0.0 - 4.0 : F32),
      (0.0 - 6.0 : F32),(0.0 - 8.0 : F32),(0.0 - 10.0 : F32),(0.0 - 12.0 : F32),
      (0.0 - 14.0 : F32),(0.0 - 142.0 : F32),142.0,14.0,12.0,10.0,8.0,6.0,4.0,2.0,48.0]
    # Straddle the 64, 128 and 512 px boundaries in both directions.
    # The 798 px move fits the overlap guard and 800 px falls back.
    +edges : List<&2,F32> = [(0.0 - 62.0 : F32),62.0,(0.0 - 64.0 : F32),64.0,(0.0 - 66.0 : F32),66.0,
      (0.0 - 126.0 : F32),126.0,(0.0 - 128.0 : F32),128.0,(0.0 - 130.0 : F32),130.0,
      (0.0 - 256.0 : F32),256.0,(0.0 - 510.0 : F32),510.0,(0.0 - 512.0 : F32),512.0,
      (0.0 - 514.0 : F32),514.0,(0.0 - 798.0 : F32),798.0,(0.0 - 800.0 : F32),800.0]
    sample(Bench.fixture("table"),fs,1600,1120,2,edges)
    sample(Bench.fixture("inline"),fs,978,914,2,edges)
    IO.print("PASS 48 boundary and fallback frames against full draws")
    sample(Bench.fixture("inline"),fs,1600,1120,2,short)
    sample(Bench.fixture("table"),fs,1600,1120,2,short)
    sample(Bench.fixture("inline"),fs,878,782,2,mixed)
    sample(Bench.fixture("table"),fs,1446,998,2,mixed)
    sample(Bench.fixture("table"),fs,1600,1120,2,loop)
    sample(Bench.fixture("inline"),fs,1600,1120,2,loop)
    sample(Bench.fixture("inline"),fs,878,782,2,moves)
    sample(Bench.fixture("table"),fs,800,560,1,moves)
    sample(Bench.markup("<style>p{background:#efe8d7;text-decoration:underline;line-height:20px;font-size:20px}</style>","Ç"),fs,1446,998,2,moves)
    IO.print("PASS every visible pixel on four round trips, partial edges, all even offsets modulo 16, underlines and 1x fallback")
