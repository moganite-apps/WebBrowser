# Go through the worker format, browser reflow and actual cached draw path.
import Base
import ./Browser.bend as B
import ./Content.bend as C
import ./BrowseCheck.bend as Test
import ./ImageCheck.bend as I
import ./Photo.bend as T
import ./View.bend as V
import ./StyledHtml.bend as Html
import ./Sheets.bend as Sheets
import ./Cascade.bend as Rules
import ./StyleBench.bend as Bench
import ../navigation/Layout.bend as L
import ../navigation/History.bend as H
import ../navigation/Pages.bend as D
import ../reader/Flow.bend as F
import ../redraw/Check.bend as Q
import ../../../UniiBots/native/window/Png.bend as PNG
import bend-kit-url@0.4.1.0/url.bend as U

def card(cls: String, n: String, title: String, desc: String, path: String) -> String:
  "<article class='" ++ cls ++ "'><p class='cap'>" ++ n ++ "</p><h2>" ++ title ++ "</h2><p class='story'>"
    ++ desc ++ "</p><a class='read' href='/" ++ path ++ "'>Ler roteiro</a></article>"

def page() -> String:
  "<head><style>body{margin:0;background:#f9f7f1;color:#182f29;font-size:16px;line-height:22px}"
    ++ "h1,h2,p,a{margin:0}a{color:#182f29;font-weight:700;text-decoration:none}"
    ++ "nav{display:flex;justify-content:space-between;align-items:center;background:#153b32;padding:14px 28px}"
    ++ "nav a{color:#f8f5e9;font-size:14px}.logo{font-size:24px;line-height:32px;color:#e2fa77}"
    ++ "header{display:flex;flex-direction:column;gap:8px;padding:28px 28px 24px}"
    ++ ".cap{font-size:12px;font-weight:700;line-height:16px}h1{font-size:44px;line-height:52px}"
    ++ "main{display:flex;flex-wrap:wrap;gap:12px;padding:0 28px}"
    ++ "article{display:flex;flex-direction:column;justify-content:space-between;gap:18px;flex:1 1 170px;padding:20px;height:172px}"
    ++ "h2{font-size:24px;line-height:30px}.one{background:#dceb9c}.two{background:#f7c1a7}.three{background:#bdded9}"
    ++ ".story{font-size:15px;line-height:21px}.read{font-size:14px;text-decoration:underline}"
    ++ "footer{display:flex;justify-content:space-between;padding:20px 28px;color:#4a645d}"
    ++ "</style></head><body><nav><a href='/' class='logo'>Vereda</a><a href='/mapa'>Mapa de trilhas</a>"
    ++ "<a href='/sobre'>Sobre</a></nav><header><p class='cap'>CADERNO DE CAMPO   /   03</p>"
    ++ "<h1>Caminhos do Cerrado</h1><p>Três roteiros para conhecer a paisagem de perto.</p></header>"
    ++ "<main>" ++ card("one","01","A serra","Paredões de arenito e a sombra dos buritis.","serra")
    ++ card("two","02","O campo","Flores que se abrem nas primeiras chuvas.","campo")
    ++ card("three","03","O rio","Águas transparentes e matas de galeria.","rio")
    ++ "</main><footer><p class='cap'>MATO GROSSO DO SUL</p><p class='cap'>GUIA DE VIAGEM</p></footer></body>"

def hit(l: L.Layout, x: U32, y: U32, id: U32) -> Bool:
  U32.is_eq(L.link_at(l,U32.to_f32(x),U32.to_f32((52 + y : U32)),0),id)

def open(+url: String, data: String, +cfg: B.Config) -> B.State:
  B.land(C.decode(String.lines("OK\t" ++ url ++ "\n" ++ data)),Test.page(B.initial(cfg)),H.visit(H.start(),D.Web{url}),cfg,False{})

def external(cfg: B.Config) -> B.State:
  doc = Html.parse(U.Abs{"https","site.test",443,"/one"},"<link rel='stylesheet' href='theme.css'><body><nav><a href='/a'>A</a><a href='/b'>B</a><a href='/c'>C</a><a hidden href='/d'>D</a></nav></body>")
  css : String = "body{margin:0}nav{display:flex;flex-wrap:wrap;padding:20px;gap:16px 12px}a{margin:0;padding:8px;width:180px;line-height:24px}"
  data = Html.render(doc,[Sheets.Sheet{"https://site.test/theme.css",Rules.unsorted(css)}])
  open("https://site.test/one",data,cfg)

def row(css: String, +items: String, cfg: B.Config) -> L.Layout:
  I.layout(I.open("<style>body,a{margin:0}nav{display:flex;" ++ css ++ "}a{width:100px;line-height:20px}</style><body><nav>" ++ items ++ "</nav></body>",cfg))

def geometry(+cfg: B.Config, fs: F.Fonts) -> IO(Unit):
  +s = external(cfg)
  +wide = I.layout(s)
  +small = I.layout(B.resized(s,B.Config{"",fs,380,508,2}))
  +ab : String = "<a href='/a'>A</a><a href='/b'>B</a>"
  +back = row("flex-direction:row-reverse;justify-content:space-between;align-items:center;height:80px",ab,cfg)
  +col = row("flex-direction:column-reverse;gap:10px;align-items:flex-end",ab,cfg)
  +grow = row("gap:20px","<a style='flex:1' href='/a'>A</a><a style='flex:2' href='/b'>B</a>",cfg)
  +shift = row("padding:20px","<a style='position:relative;top:-8px;left:6px' href='/a'>A</a><a href='/b'>B</a>",cfg)
  do IO<Unit>:
    Q.assert(hit(wide,20,20,1) && hit(wide,215,59,1) && hit(wide,216,25,0) && hit(wide,228,22,2) && hit(wide,436,25,3),"padding or horizontal gap")
    Q.assert(hit(small,20,76,2) && hit(small,20,75,0) && hit(small,20,132,3) && hit(small,228,22,0),"wrap after resize")
    Q.assert(hit(back,700,30,1) && hit(back,0,30,2) && hit(back,700,29,0),"reverse row and center")
    Q.assert(hit(col,700,0,2) && hit(col,700,30,1) && hit(col,699,30,0),"reverse column and gap")
    Q.assert(hit(grow,259,0,1) && hit(grow,260,0,0) && hit(grow,280,0,2),"proportional growth")
    Q.assert(hit(shift,26,12,1) && hit(shift,25,12,0) && hit(shift,126,20,2),"relative positioning")

def pictures(xs: List<&2,T.Slot>, +l: L.Layout) -> Bool:
  match xs:
    case T.Slot{T.Asset{a,112,112,c},0,0} <> T.Slot{T.Asset{b,112,112,d},132,0} <> Nil{}:
      hit(l,131,1,0) && hit(l,132,1,2)
    case _: False{}

def scroll(+cfg: B.Config, +fs: F.Fonts) -> IO(Unit):
  +s = I.open("<style>body,p,a{margin:0}nav{display:flex;gap:20px}footer{display:flex;height:560px}</style><body><nav><a href='/a'><img src='/a.png' width='112' height='112'></a><a href='/b'><img src='/b.png' width='112' height='112'></a></nav><nav><p>Left</p><p>Right</p></nav><footer>End</footer></body>",cfg)
  +loaded = I.inject(s,I.ready(I.slots(s)))
  do IO<Unit>:
    Q.assert(pictures(I.slots(s),I.layout(s)),"image positions and links")
    +moved : B.State <- B.control(Test.page(loaded),Scroll{240.0,300.0,0.0,(0.0 - 48.0 : F32)},cfg,False{})
    Q.assert((H.scroll(Test.history(moved)) > 0.0 : F32),"expected actual scroll")
    old : V.Frame <- IO.pure(V.Frame,Bench.draw(loaded,fs,[]))
    cached : Image = Test.pixels(I.advance(loaded,moved,fs,old))
    expected : Image = Test.pixels(V.draw(moved,fs,2,1600,1120,False{},[]))
    Q.assert(V.reuse(loaded,moved) && U32.is_zero(Q.diff(11n,cached,expected,0,0,1600,1120)),"cached siblings after scroll")

def main() -> IO(Unit):
  do IO<Unit>:
    +fs : F.Fonts <- F.prepared("build/reader/")
    +cfg : B.Config = B.Config{"",fs,800,508,2}
    markup : String = Html.read(U.Abs{"https","vereda.test",443,"/"},page())
    +s : B.State <- IO.pure(B.State,open("https://vereda.test/",markup,cfg))
    PNG.Png.save("build/flex/layout.png",Test.image(s,fs),2048,1600,1120)
    narrow : B.State = B.resized(s,B.Config{"",fs,380,820,2})
    PNG.Png.save("build/flex/narrow.png",Test.pixels(V.draw(narrow,fs,2,760,1744,True{},[])),2048,760,1744)
    geometry(cfg,fs)
    IO.print("PASS reflow, gaps, alignment, proportional widths and relative links")
    scroll(cfg,fs)
    IO.print("PASS image hit testing and cached scroll pixels")
