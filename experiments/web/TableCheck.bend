# Offline checks and two samples from the browser's own rasterizer.
import Base
import ./Browser.bend as B
import ./View.bend as V
import ./BrowseCheck.bend as Test
import ./ImageCheck.bend as I
import ./InlineCheck.bend as Inline
import ./FlexCheck.bend as Flex
import ./StyleBench.bend as Bench
import ./Photo.bend as P
import ./StyledHtml.bend as Html
import ./Cascade.bend as Rules
import ./Sheets.bend as Sheets
import ./FlexStyle.bend as Options
import ../navigation/Layout.bend as L
import ../navigation/History.bend as H
import ../navigation/Mobile.bend as Pixel
import ../reader/Flow.bend as F
import ../redraw/Check.bend as Q
import ../../../UniiBots/native/window/Png.bend as PNG
import bend-kit-url@0.4.1.0/url.bend as U

def sample() -> String:
  "<style>body{margin:0;background:#f7f6f0;color:#173c33;font-size:15px;line-height:21px}"
    ++ "nav{display:flex;justify-content:space-between;background:#123e33;padding:16px 24px}"
    ++ "nav a{color:white;font-size:14px;font-weight:bold;text-decoration:none}.brand{color:#dcf888;font-size:22px}"
    ++ "p{margin:0}.label{padding:23px 24px 6px;font-size:12px;font-weight:700;color:#427565}"
    ++ "h1{font-size:34px;line-height:40px;margin:0;padding:0 24px 20px}"
    ++ "table{width:94%;margin:0 auto;border-spacing:0;background:#ffffff}"
    ++ "th,td{text-align:left;padding:12px 10px}th{background:#185343;color:#fff;font-size:13px}"
    ++ ".band{background:#e9f0e7}.date{background:#d4ed93;font-weight:bold}"
    ++ ".end{text-align:right}a{color:#145748;font-weight:bold}.foot{font-size:13px;color:#526e65;padding:16px 24px}"
    ++ "</style><body><nav><a href='/' class='brand'>Vereda</a><a href='/roteiros'>Roteiros</a></nav>"
    ++ "<p class='label'>MATO GROSSO DO SUL &nbsp; / &nbsp; GUIA DE VIAGEM</p><h1>Saídas de Campo Grande</h1>"
    ++ "<table><thead><tr><th>Saída</th><th>Destino</th><th class='end'>Portão</th></tr></thead>"
    ++ "<tbody><tr><td class='date' colspan='3'>Quarta-feira, 16 de dezembro</td></tr>"
    ++ "<tr><td>06:30</td><td><a href='/bonito'>Bonito</a></td><td class='end'>04</td></tr>"
    ++ "<tr class='band'><td>08:10</td><td><a href='/rio'>Rio Verde de Mato Grosso</a></td><td class='end'>12</td></tr>"
    ++ "<tr><td>10:45</td><td><a href='/corumba'>Corumbá</a></td><td class='end'>03</td></tr>"
    ++ "<tr class='band'><td>13:15</td><td><a href='/miranda'>Miranda</a></td><td class='end'>09</td></tr>"
    ++ "<tr><td>16:00</td><td><a href='/bodoquena'>Bodoquena</a></td><td class='end'>07</td></tr></tbody></table>"
    ++ "<p class='foot'>Horários ilustrativos em hora local.</p></body>"

def data() -> String:
  "<link rel='stylesheet' href='/t.css'><body><table cellspacing='8' cellpadding='6'><tbody>"
    ++ "<tr><td><a href='/a'>A</a></td><td><a href='/b'>B</a></td></tr>"
    ++ "<tr hidden><td><a href='/hide'>X</a></td></tr>"
    ++ "<tr><td></td><td><a href='/c'>C</a></td></tr>"
    ++ "<tr><td colspan='2' class='bar'><a href='/d'>D</a></td></tr></tbody></table></body>"

def linked(cfg: B.Config) -> B.State:
  page = Html.parse(U.Abs{"https","site.test",443,"/"},data())
  css : String = "body{margin:0;line-height:20px}table{width:100%;border-collapse:collapse}td{width:50%;padding:4px}.bar{background:#af462a}"
  markup = Html.render(page,[Sheets.Sheet{"https://site.test/t.css",Rules.unsorted(css)}])
  Flex.open("https://site.test/",markup,cfg)

def aligned(+l: L.Layout, +mid: U32) -> Bool:
  +x = (mid + 4 : U32)
  U32.is_eq(L.count(l),4) && Flex.hit(l,4,4,1) && Flex.hit(l,x,4,2) && Flex.hit(l,x,32,3)
    && Flex.hit(l,4,60,4) && Flex.hit(l,3,4,0) && Flex.hit(l,4,24,0)
    && Flex.hit(l,4,32,0) && Flex.hit(l,mid,4,0) && Flex.hit(l,x,60,0)

def photo(xs: List<&2,P.Slot>, +l: L.Layout) -> Bool:
  match xs:
    case P.Slot{P.Asset{src,24,24,bg},+x,+y} <> Nil{}:
      (x > 100 : U32) && Flex.hit(l,x,y,1) && Flex.hit(l,(x + 24 : U32),y,0)
    case _: False{}

def ordinary(rows: List<&2,F.Line>) -> Bool:
  match rows:
    case F.Line{+y,a,"One"} <> F.Line{v,b,"Two"} <> F.Line{+z,c,"Next"} <> Nil{}:
      U32.is_eq(y,v) && (z > y : U32)
    case _: False{}

def bad(opts: Maybe<&2,Options.Options>) -> Bool:
  match opts:
    case None{}: True{}
    case _: False{}

def image_link(cfg: B.Config) -> IO(Unit):
  +s = I.open("<table><tr><td>One</td><td><a href='/p'><img src='/p.png' width='24' height='24'></a></td></tr></table>",cfg)
  Q.assert(photo(I.slots(s),I.layout(s)),"linked image in the second column")

def bare(cfg: B.Config) -> IO(Unit):
  s = I.open("<table><tr><th>One</th><th>Two</th></tr><tr><td>Next</td></tr></table>",cfg)
  Q.assert(ordinary(Inline.lines(I.layout(s))),"bare HTML table")

def nested(cfg: B.Config) -> IO(Unit):
  s = I.open("<style>body{margin:0}a:link{line-height:15pt}</style><center><table width='50%' cellpadding='0' cellspacing='0'>"
    ++ "<tr><td><table cellspacing='3' cellpadding='2'><tr><td><a href='/a'>Here</a></td></tr></table></td></tr></table></center>",cfg)
  +l = I.layout(s)
  Q.assert(Flex.hit(l,205,5,1) && Flex.hit(l,204,5,0) && Flex.hit(l,205,4,0) && Flex.hit(l,205,25,0),"nested table, spacing and centering")

def check(+cfg: B.Config, +fs: F.Fonts) -> IO(Unit):
  +opts : String = ":0,0,0,0,0,0,0,100,6000000,4,6000000,0,0,0"
  do IO<Unit>:
    Q.assert(bad(Options.parse("C0" ++ opts)) && bad(Options.parse("C33" ++ opts)),"unsafe span")
    bare(cfg)
    nested(cfg)
    image_link(cfg)
    +wide : B.State <- IO.pure(B.State,linked(cfg))
    small : L.Layout = I.layout(B.resized(wide,B.Config{"",fs,380,508,2}))
    Q.assert(aligned(I.layout(wide),400) && aligned(small,190),"cell anchors, hidden rows, empty cells or reflow")
    +out : Image <- IO.pure(Image,Test.image(wide,fs))
    Q.assert(Bool.not(U32.is_eq(Pixel.pixel(11n,out,1500,226),Pixel.pixel(11n,out,1500,134))),"colspan fill")
    +one : B.State <- Test.batch([Key{9,True{}}],wide,cfg)
    two : B.State <- Test.batch([Key{9,True{}}],one,cfg)
    Q.assert(U32.is_eq(H.focus(Test.history(one)),1) && U32.is_eq(H.focus(Test.history(two)),2),"table tab order")
    IO.print("PASS table headings, column edges, spanning fill, image links, external styles, Tab and resize")

def scroll(+cfg: B.Config, +fs: F.Fonts) -> IO(Unit):
  +s = I.open(Bench.fixture("table"),cfg)
  do IO<Unit>:
    Q.assert(U32.is_eq(L.count(I.layout(s)),30),"expected all 30 table links")
    +moved : B.State <- B.control(Test.page(s),Scroll{240.0,300.0,0.0,(0.0 - 128.0 : F32)},cfg,False{})
    old : V.Frame <- IO.pure(V.Frame,Bench.draw(s,fs,[]))
    cached : Image = Test.pixels(I.advance(s,moved,fs,old))
    ref : Image = Test.pixels(V.draw(moved,fs,2,1600,1120,False{},[]))
    Q.assert(V.reuse(s,moved) && (H.scroll(Test.history(moved)) > 0.0 : F32),"table scroll")
    Q.assert(U32.is_zero(Q.diff(11n,cached,ref,0,0,1600,1120)),"cached table pixels")
    IO.print("PASS 30 rows after scrolling, pixel for pixel")

def main() -> IO(Unit):
  do IO<Unit>:
    +fs : F.Fonts <- F.prepared("build/reader/")
    +cfg : B.Config = B.Config{"",fs,800,508,2}
    +s : B.State <- IO.pure(B.State,Inline.open(sample(),cfg))
    PNG.Png.save("build/table/wide.png",Test.image(s,fs),2048,1600,1120)
    narrow : B.State = B.resized(s,B.Config{"",fs,380,820,2})
    PNG.Png.save("build/table/narrow.png",Test.pixels(V.draw(narrow,fs,2,760,1744,True{},[])),2048,760,1744)
    check(cfg,fs)
    scroll(cfg,fs)
