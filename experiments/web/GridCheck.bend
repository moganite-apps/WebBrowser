# One document, three viewport widths. The two narrower layouts reuse the
# worker reply and exercise the browser's normal resize path.
import Base
import ./Browser.bend as B
import ./TableCheck.bend as Table
import ./InlineCheck.bend as Inline
import ./StyleBench.bend as Bench
import ./Photo.bend as P
import ./PhotoScrollCheck.bend as Photos
import ./Sheets.bend as Sheets
import ./Cascade.bend as Rules
import ./FlexStyle.bend as Options
import ../navigation/Layout.bend as L
import ../navigation/History.bend as H
import ../redraw/Check.bend as Q
import ./BrowseCheck.bend as Test
import ./ImageCheck.bend as I
import ./FlexCheck.bend as Flex
import ./StyledHtml.bend as Html
import bend-kit-url@0.4.1.0/url.bend as U
import ./View.bend as V
import ../reader/Flow.bend as F
import ../../../UniiBots/native/window/Png.bend as PNG

def card(color: String, region: String, title: String, text: String, route: String) -> String:
  "<article style='background:" ++ color ++ "'><p class='cap'>" ++ region ++ "</p><h2>" ++ title
    ++ "</h2><p>" ++ text ++ "</p><a href='/" ++ route ++ "'>Ver roteiro</a></article>"

def page() -> String:
  "<style>body{margin:0;background:#faf9f5;color:#202b36;font-size:15px;line-height:20px}"
    ++ "h1,h2,p,a{margin:0}a{font-size:14px;font-weight:bold;color:#243247;text-decoration:underline}"
    ++ "nav,footer{display:flex;align-items:center;justify-content:space-between;padding:12px 24px}"
    ++ "nav{background:#1c3645;color:#fff}.logo{font-size:24px;line-height:30px;font-weight:bold}"
    ++ ".cap{font-size:12px;line-height:16px;font-weight:bold}header{display:flex;flex-direction:column;padding:18px 24px 14px}"
    ++ "h1{font-size:36px;line-height:44px}h2{font-size:23px;line-height:28px}"
    ++ "main{display:grid;grid-template-columns:repeat(auto-fit, minmax(210px, 1fr));gap:14px 12px;padding:0 24px}"
    ++ "article{display:flex;flex-direction:column;gap:8px;padding:16px}"
    ++ "</style><body><nav><p class='logo'>Atlas</p><p class='cap'>GUIA DE BOLSO   /   01</p></nav>"
    ++ "<header><h1>Brasil de perto</h1><p>Seis paradas para um fim de semana.</p></header><main>"
    ++ card("#f9d8c3","01   /   PERNAMBUCO","Olinda","Casas coloridas e vistas do mar no Alto da Sé.","olinda")
    ++ card("#cfe7df","02   /   MATO GROSSO DO SUL","Bonito","Flutuação nas águas claras do Rio da Prata.","bonito")
    ++ card("#dce4fb","03   /   MINAS GERAIS","Ouro Preto","Igrejas e ateliês ao longo das ladeiras de pedra.","ouro-preto")
    ++ card("#eee3bf","04   /   BAHIA","Lençóis","Cachoeiras e trilhas na Chapada Diamantina.","lencois")
    ++ card("#e7dbef","05   /   RIO DE JANEIRO","Paraty","Ruas de pedra entre a serra e a baía.","paraty")
    ++ card("#dde8c0","06   /   PARÁ","Belém","Frutas e temperos nas bancas do Ver-o-Peso.","belem")
    ++ "</main><footer><p class='cap'>ATLAS   /   BRASIL</p><p>6 destinos</p></footer></body>"

def save(path: String, +s: B.State, +fs: F.Fonts, +w: U32, +h: U32) -> IO(Unit):
  state = B.resized(s,B.Config{"",fs,w,h,2})
  +pw = (2 * w : U32)
  +ph = (2 * (h + 52) : U32)
  PNG.Png.save(path,Test.pixels(V.draw(state,fs,2,pw,ph,True{},[])),2048,pw,ph)

def anchors() -> String:
  "<a href='/a'>A</a><a href='/b'>B</a>"

def external(cfg: B.Config) -> B.State:
  doc = Html.parse(U.Abs{"https","atlas.test",443,"/"},"<link rel='stylesheet' href='theme.css'><body>"
    ++ "<main style='grid-template-columns:1fr'>" ++ anchors() ++ "<a hidden href='/skip'>X</a>"
    ++ "<a href='/c'>C</a><a href='/d'>D</a></main></body>")
  css : String = "body,a{margin:0;line-height:20px}main{display:grid;gap:8px 10px;"
    ++ "grid-template-columns:repeat(auto-fit, minmax(200px, 1fr)) !important}"
  data = Html.render(doc,[Sheets.Sheet{"https://atlas.test/theme.css",Rules.unsorted(css)}])
  Flex.open("https://atlas.test/",data,cfg)

def row(template: String, cfg: B.Config) -> L.Layout:
  I.layout(I.open("<style>body,a{margin:0;line-height:20px}main{display:grid;gap:10px;grid-template-columns:"
    ++ template ++ "}</style><body><main>" ++ anchors() ++ "</main></body>",cfg))

def geometry(+cfg: B.Config, +fs: F.Fonts) -> IO(Unit):
  +s = external(cfg)
  +wide = I.layout(s)
  +mid = I.layout(B.resized(s,B.Config{"",fs,560,508,2}))
  +small = I.layout(B.resized(s,B.Config{"",fs,380,508,2}))
  +fit = row("repeat(auto-fit,minmax(200px,1fr))",cfg)
  +fill = row("repeat(auto-fill,minmax(200px,1fr))",cfg)
  +mixed = row("160px 1fr",cfg)
  +ratio = row("1fr 2fr",cfg)
  +reset = row("repeat(2,minmax(0, 1fr));grid-template-columns:repeat(33,1fr)",cfg)
  +opts : String = ":1,0,0,0,0,0,0,100,6000000,4,6000000,0,0,0"
  do IO<Unit>:
    Q.assert(U32.is_eq(L.count(wide),4) && Flex.hit(wide,259,0,1) && Flex.hit(wide,260,0,0)
      && Flex.hit(wide,270,0,2) && Flex.hit(wide,540,0,3) && Flex.hit(wide,799,19,3),"columns, gaps or hidden child")
    Q.assert(Flex.hit(wide,0,27,0) && Flex.hit(wide,259,28,4) && Flex.hit(wide,270,28,0),"partial row")
    Q.assert(Flex.hit(mid,285,0,2) && Flex.hit(mid,0,28,3) && Flex.hit(small,0,28,2) && Flex.hit(small,379,84,4),"reflow")
    Q.assert(Flex.hit(fit,394,0,1) && Flex.hit(fit,405,0,2) && Flex.hit(fill,270,0,2) && Flex.hit(fill,540,0,0),"auto-fit vs auto-fill")
    Q.assert(Flex.hit(mixed,159,0,1) && Flex.hit(mixed,170,0,2) && Flex.hit(ratio,262,0,1) && Flex.hit(ratio,273,0,2),"fixed and fractional tracks")
    Q.assert(Flex.hit(reset,405,0,2) && Table.bad(Options.parse("G35,0" ++ opts))
      && Table.bad(Options.parse("G0,5000000" ++ opts)) && Table.bad(Options.parse("G0,1,1,1,1,1,1,1,1,1" ++ opts)),"invalid CSS or reply")
    +one : B.State <- Test.batch([Key{9,True{}}],s,cfg)
    two : B.State <- Test.batch([Key{9,True{}}],one,cfg)
    Q.assert(U32.is_eq(H.focus(Test.history(one)),1) && U32.is_eq(H.focus(Test.history(two)),2),"grid tab order")
    IO.print("PASS external grid, cascade, resize, partial rows, fractional sizing, protocol and Tab")

def roles(+cfg: B.Config) -> IO(Unit):
  +style : String = "<style>body,a,th,td{margin:0;padding:0;line-height:20px}table{border-collapse:collapse;width:100%}"
    ++ "th,td{display:grid;grid-template-columns:1fr 1fr}</style>"
  body = "<body><table><tr><th>" ++ anchors() ++ "</th></tr><tr><td>" ++ anchors() ++ "</td></tr></table></body>"
  +cells = I.layout(I.open(style ++ body,cfg))
  +link = I.layout(I.open(style ++ "<body><a href='/a' style='display:grid;padding:10px'>A</a></body>",cfg))
  do IO<Unit>:
    Q.assert(U32.is_eq(L.count(cells),4) && Flex.hit(cells,400,0,2) && Flex.hit(cells,400,20,4),"grid on table cells")
    Q.assert(Flex.hit(link,799,39,1) && Flex.hit(link,799,40,0),"grid link padding")
    IO.print("PASS grid table cells and anchor padding")

def pictures(xs: List<&2,P.Slot>, +l: L.Layout, x: U32, y: U32) -> Bool:
  match xs:
    case P.Slot{P.Asset{a,112,112,bg},0,0} <> P.Slot{P.Asset{b,112,112,c},+left,+top} <> Nil{}:
      U32.is_eq(left,x) && U32.is_eq(top,y) && Flex.hit(l,left,top,2) && Flex.hit(l,(left + 112 : U32),top,0)
    case _: False{}

def images(+cfg: B.Config, +fs: F.Fonts) -> IO(Unit):
  html = "<style>body,a,p{margin:0}main{display:grid;grid-template-columns:repeat(auto-fit,minmax(200px,1fr));gap:8px 10px}</style>"
    ++ "<body><main><a href='/a'><img src='/a.png' width='112' height='112'></a>"
    ++ "<a href='/b'><img src='/b.png' width='112' height='112'></a></main>" ++ Bench.paragraphs(24n,"M") ++ "</body>"
  +s = I.open(html,cfg)
  +small = B.resized(s,B.Config{"",fs,380,508,2})
  +ready = I.inject(s,I.ready(I.slots(s)))
  do IO<Unit>:
    Q.assert(pictures(I.slots(s),I.layout(s),405,0) && pictures(I.slots(small),I.layout(small),0,120),"linked image resize")
    Photos.compare(s,ready,fs,Bench.draw(s,fs,[]))
    Photos.sample(ready,fs,1600,1120,2,Photos.roundtrip(14.0))
    IO.print("PASS linked image reflow, arrival and 32 scroll frames")

def main() -> IO(Unit):
  do IO<Unit>:
    +fs : F.Fonts <- F.prepared("build/reader/")
    +cfg : B.Config = B.Config{"",fs,800,508,2}
    +s : B.State <- IO.pure(B.State,Flex.open("https://atlas.test/",Html.read(U.Abs{"https","atlas.test",443,"/"},page()),cfg))
    PNG.Png.save("build/svg/grid-wide.png",Test.image(s,fs),2048,1600,1120)
    save("build/svg/grid-all.png",s,fs,800,540)
    save("build/svg/grid-medium.png",s,fs,560,696)
    save("build/svg/grid-narrow.png",s,fs,380,812)
    geometry(cfg,fs)
    roles(cfg)
    images(cfg,fs)
    Photos.sample(B.resized(s,B.Config{"",fs,560,508,2}),fs,1120,1120,2,Photos.mixed())
    Photos.sample(B.resized(s,B.Config{"",fs,380,508,1}),fs,380,560,1,Photos.mixed())
    IO.print("PASS 36 mixed scroll frames at 1x and 2x")
    Flex.geometry(cfg,fs)
    Inline.probe(cfg,fs)
    Table.check(cfg,fs)
