# Offline vector fixtures. "tile" produces the same packed image that the
# browser reads from an image worker, without requesting a URL.
import Base
import ./Svg.bend as Svg
import ./Photo.bend as T
import ./Blit.bend as Blit

def check(ok: Bool, message: String) -> IO(Unit):
  match ok:
    case True{}: IO.pure(Unit,Unit{})
    case False{}: IO.die(Unit,1,message)

def mark() -> String:
  "<svg xmlns='http://www.w3.org/2000/svg' viewBox='-2 -2 24 24'>"
    ++ "<title>Parque</title><rect x='-2' y='-2' width='24' height='24' fill='green'/>"
    ++ "<g fill='#fff'><path d='M10 1 18 14H12v4H8v-4H2Z'/></g></svg>"

def tile(+w: U32, +h: U32, src: String) -> String:
  Svg.decode(T.Asset{"",w,h,66051},src)

def read(+w: U32, +h: U32, src: String) -> Maybe<&2,Image>:
  T.done(T.read(T.side(T.Asset{"",w,h,66051}),tile(w,h,src)))

def color(img: Image) -> U32:
  match img:
    case Pix{c}: c
    case _: 16777216

def pixel(value: Maybe<&2,Image>, side: U32, x: U32, y: U32) -> U32:
  match value:
    case Some{img}: color(Blit.tile(10n,img,side,x,y,1,False{}))
    case _: 16777216

def rejected(body: String) -> Bool:
  String.is_empty(tile(18,18,"<svg viewBox='0 0 18 18'><rect width='12' height='12'/>" ++ body ++ "</svg>"))

def repeat(n: Nat, +s: String) -> String:
  match n:
    case 0n: s
    case 1n+k: repeat(k,s ++ s)

def artwork() -> IO(Unit):
  +styles : String = "<style>.skip{display:none;}.surface{fill:url(#sea);}</style>"
  +ramp : String = "<linearGradient id='sea' gradientUnits='userSpaceOnUse' x1='0' y1='0' x2='4' y2='0' "
    ++ "gradientTransform='matrix(-2 0 0 2 8 0)'><stop offset='0' style='stop-color:#ff0000'/>"
    ++ "<stop offset='1' stop-color='#0000ff'/></linearGradient>"
  +img = read(8,8,"<svg>" ++ styles ++ ramp ++ "<rect class='surface' width='8' height='8'/>"
    ++ "<g class='skip'><rect fill='white' width='8' height='8'/></g></svg>")
  +tail : String = "6 8 8 4 H0Z'/></svg>"
  +prefix : String = "<svg><path d='M0 4C1 0 3 0 4 4"
  do IO<Unit>:
    check(U32.is_eq(pixel(img,8,0,3),1048815) && U32.is_eq(pixel(img,8,7,3),15663120),"mirrored local ramp and hidden layer")
    check(String.eq(tile(8,8,prefix ++ "S" ++ tail),tile(8,8,prefix ++ "C5 8 " ++ tail))
      && String.eq(tile(8,8,prefix ++ "s2 4 4 0 H0Z'/></svg>"),tile(8,8,prefix ++ "S" ++ tail)),"smooth controls")
    check(rejected(styles ++ "<path class='surface' d='M0 0H5V5Z'/>") && rejected(styles ++ "<g class='skip'><script/></g>")
      && rejected("<style>.s{fill:url(https://other.test/a)}</style><rect class='s' width='8' height='8'/>")
      && rejected("<!DOCTYPE svg SYSTEM 'file'>"),"unresolved, external and active content")
    IO.print("PASS local gradients, class fills, hidden groups and smooth cubics")

def tests() -> IO(Unit):
  +xml = read(8,8,"<?xml version='1.0'?>\n<!-- badge --><svg viewBox = \"0 0 8 8\"><rect width='8' height='8' fill='blue'></rect></svg>")
  +logo = read(96,96,mark())
  +fit = read(16,8,"<svg viewBox='4 4 8 8'><path fill='#F60' d='m4 4h8v8h-8z'/></svg>")
  +hole = read(8,8,"<svg><path fill-rule='evenodd' d='M0 0H8V8H0z M2 2H6V6H2z'/></svg>")
  +solid = read(8,8,"<svg><path d='M0 0H8V8H0z M2 2H6V6H2z'/></svg>")
  +dots = read(16,16,"<svg><circle cx='8' cy='8' r='8' fill='#f00'/><ellipse cx='8' cy='8' rx='2' ry='4' fill='blue'/></svg>")
  +edge = read(8,8,"<svg><rect width='8' height='8' fill='white'/><polygon points='0,0 2.5,0 2.5,8 0,8'/></svg>")
  +curve = read(16,16,"<svg><path d='M2 14C2 -2 14 -2 14 14Z' fill='red'/></svg>")
  do IO<Unit>:
    artwork()
    check(U32.is_eq(pixel(xml,8,3,3),255),"declaration, comment and quoted attributes")
    check(rejected("<path d=M0/>") && rejected("<g fill='red' fill='blue'/>") && rejected("<g a='b'/><rect"),"invalid XML")
    check(U32.is_eq(pixel(logo,128,48,48),16777215) && U32.is_eq(pixel(logo,128,10,10),32768),"viewBox, implicit lines and inherited fill")
    check(U32.is_eq(pixel(fit,16,4,4),16737792) && U32.is_eq(pixel(fit,16,11,7),16737792)
      && U32.is_eq(pixel(fit,16,3,3),66051) && U32.is_eq(pixel(fit,16,12,3),66051),"centered viewBox and matte")
    check(U32.is_eq(pixel(hole,8,3,3),66051) && U32.is_zero(pixel(hole,8,1,3)) && U32.is_zero(pixel(solid,8,3,3)),"fill rules")
    check(U32.is_eq(pixel(dots,16,0,0),66051) && U32.is_eq(pixel(dots,16,8,8),255) && U32.is_eq(pixel(dots,16,4,8),16711680),"layer order")
    check(U32.is_eq(pixel(edge,8,2,4),8421504) && U32.is_eq(pixel(edge,8,3,4),16777215),"subpixel coverage")
    check(U32.is_eq(pixel(curve,16,8,5),16711680) && U32.is_eq(pixel(curve,16,8,1),66051),"cubic curve")
    check(rejected("<script/>") && rejected("<image href='remote.png'/>") && rejected("<foreignObject/>")
      && rejected("<use href='#a'/>") && rejected("<rect onload='x'/>") && rejected("<style/>"),"active or external content")
    check(rejected("<g>") && rejected("<path d='M0 0X4 5'/>") && rejected("<path d='M0 0L1'/>")
      && rejected("<g transform='scale(2)'/>") && rejected("<path fill='url(#a)' d='M0 0L2 3'/>"),"unsupported geometry")
    check(String.is_empty(tile(8,8,"<svg viewBox='0 0 0 5'><rect width='8' height='8'/></svg>"))
      && String.is_empty(tile(8,8,"<!DOCTYPE svg>" ++ mark())) && String.is_empty(tile(497,8,mark()))
      && String.is_empty(tile(8,8,mark() ++ repeat(15n," "))),"document bounds")
    check(rejected(repeat(4n,"<circle r='3'/>")) && rejected(repeat(7n,"<g/>"))
      && rejected("<path d='M0 0" ++ repeat(7n,"h2") ++ "'/>"),"geometry budgets")
    IO.print("PASS SVG paths, shapes, viewBox, winding, antialiasing, layers, limits and unsupported content")

def run(args: List<String>) -> IO(Unit):
  match args:
    case _ <> "tile" <> Nil{}: IO.write(tile(96,96,mark()))
    case _ <> "large" <> Nil{}: IO.write(tile(384,256,mark()))
    case _: tests()

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    run(args)
