# Windowless geometry and pixel checks, including an independent reference
# made from a solid CSS box rather than a second copy of the image path.
import Base
import ./BackgroundCheck.bend as Prior
import ./MediaBench.bend as M
import ./ImageCheck.bend as I
import ./Photo.bend as T
import ./Gallery.bend as G
import ./View.bend as V
import ./StyleBench.bend as Bench
import ./PhotoScrollCheck.bend as Photos
import ./Browser.bend as B
import ./BrowseCheck.bend as Test
import ./Values.bend as Color
import ../navigation/Layout.bend as L
import ../navigation/Mobile.bend as Pixel
import ../reader/Flow.bend as F
import ../redraw/Check.bend as Q

def matches(xs: List<&2,T.Slot>, w: U32, h: U32, x: U32, y: U32) -> Bool:
  match xs:
    case T.Slot{T.Asset{url,a,b,bg},l,t} <> Nil{}:
      U32.is_eq(a,w) && U32.is_eq(b,h) && U32.is_eq(l,x) && U32.is_eq(t,y)
    case _: False{}

def stamp(xs: List<&2,T.Slot>, img: Image) -> List<&2,G.Entry>:
  match xs:
    case T.Slot{key,x,y} <> Nil{}: [G.prepare(key,x,y,Some{img})]
    case _: []

def fixture(prop: String) -> String:
  "<style>body{margin:0;color:#172331}div{position:relative;width:161px;height:63px;" ++ prop
    ++ "}a{color:#102439}span{background-color:#fdcf82}</style>"
    ++ "<body><div>Mar <a href='/map'>mapa</a> <span>sol</span></div>"
    ++ Bench.paragraphs(18n,"A") ++ "</body>"

def equal(+s: B.State, +other: B.State, +fs: F.Fonts, +u: U32, +n: Nat) -> IO(Unit):
  +w = (800 * u : U32)
  +h = (560 * u : U32)
  v = Test.pixels(V.draw(s,fs,u,w,h,True{},[]))
  ref = Test.pixels(V.draw(other,fs,u,w,h,False{},[]))
  Q.assert(U32.is_zero(Q.diff(n,v,ref,0,0,w,h)),"solid reference at " ++ U32.show(u))

def box(css: String, cfg: B.Config) -> B.State:
  I.open("<style>body{margin:0}div{width:320px;height:101px;background-image:url(Map.svg);"
    ++ css ++ "}</style><body><div>Map</div><p>End</p></body>",cfg)

def clipping(+cfg: B.Config, fs: F.Fonts) -> IO(Unit):
  +crop = box("background:url(Map.svg) no-repeat bottom right / 340px 120px",cfg)
  +ready = I.inject(crop,stamp(I.slots(crop),Qua{Pix{65280},Pix{255},Pix{16711680},Pix{0}}))
  +img = Test.image(ready,fs)
  do IO<Unit>:
    Q.assert(matches(I.slots(crop),340,120,0,0),"oversized asset")
    Q.assert(U32.is_eq(Pixel.pixel(11n,img,470,194),65280) && U32.is_eq(Pixel.pixel(11n,img,480,194),255)
      && U32.is_eq(Pixel.pixel(11n,img,640,194),16777215),"source offset and padding-box clip")

def responsive(cfg: B.Config, fs: F.Fonts) -> IO(Unit):
  +wide = I.open("<style>body{margin:0}div{height:80px;background-image:url(Map.svg);background-size:80px 40px;"
    ++ "background-position:75% 25%}@media(width<=400px){div{background-position:top left}}</style><body><div>River</div></body>",cfg)
  Q.assert(matches(I.slots(wide),80,40,540,10) && matches(I.slots(M.reflow(wide,fs,380)),80,40,0,0),"responsive percentage offsets")

def geometry(+cfg: B.Config, +fs: F.Fonts) -> IO(Unit):
  do IO<Unit>:
    Q.assert(matches(I.slots(box("background-position:right center;background-size:25% 31px",cfg)),80,31,240,35),"right center, percentage width")
    Q.assert(matches(I.slots(box("background-size:40px 30px;background-position:10px 7px",cfg)),40,30,10,7),"px offsets")
    Q.assert(matches(I.slots(box("background-size:40px 31px;background-position:bottom left!important;background-position:right",cfg)),40,31,0,70),"priority and reversed keywords")
    responsive(cfg,fs)
    clipping(cfg,fs)
    Q.assert(List.is_empty(&2,T.Slot,I.slots(box("background-size:1px 1px",cfg)))
      && List.is_empty(&2,T.Slot,I.slots(box("background-size:497px 30px",cfg)))
      && List.is_empty(&2,T.Slot,I.slots(box("background-position:400px 0",cfg))),"skip trackers, oversize and invisible images")
    IO.print("PASS position, size, shorthand, clipped source, budgets and responsive reflow")

def solid(+cfg: B.Config, +fs: F.Fonts) -> IO(Unit):
  +plain = I.open(fixture("background-color:#b8e0c0"),cfg)
  +s = I.open(fixture("background-image:url(Branch.svg)"),cfg)
  +ready = I.inject(s,stamp(I.slots(s),Pix{Color.solid("#b8e0c0")}))
  do IO<Unit>:
    Q.assert(matches(I.slots(ready),161,63,0,0) && U32.is_eq(L.count(I.layout(ready)),1),"image and anchor")
    Q.assert(M.same_links(L.links(I.layout(ready)),L.links(I.layout(plain))),"link moved")
    equal(ready,plain,fs,1,10n)
    equal(ready,plain,fs,2,11n)

def scroll(cfg: B.Config, +fs: F.Fonts) -> IO(Unit):
  +s = I.open(fixture("background-image:url(Branch.svg)"),cfg)
  +pattern = I.inject(s,stamp(I.slots(s),I.pattern(7n)))
  do IO<Unit>:
    Photos.compare(s,pattern,fs,Bench.draw(s,fs,[]))
    Photos.sample(pattern,fs,1600,1120,2,Photos.roundtrip(14.0))
    Photos.sample(pattern,fs,800,560,1,Photos.mixed())
    IO.print("PASS foreground ink, child fills, links, image arrival, 1x, 2x and scroll")

def rules(+fs: F.Fonts) -> IO(Unit):
  +cfg : B.Config = B.Config{"",fs,800,508,2}
  do IO<Unit>:
    geometry(cfg,fs)
    solid(cfg,fs)
    scroll(cfg,fs)

def main() -> IO(Unit):
  do IO<Unit>:
    +fs : F.Fonts <- F.prepared("build/reader/")
    rules(fs)
    Prior.rules(fs)
