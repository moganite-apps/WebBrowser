# Exercise the same decoder, layout, hit testing and glyph cache as the app.
import Base
import ./StyledHtml.bend as Html
import ./Browser.bend as B
import ./BrowseCheck.bend as T
import ./ImageCheck.bend as I
import ./FlexCheck.bend as Flex
import ./StyleBench.bend as Bench
import ./View.bend as V
import ./Photo.bend as Photo
import ./Gallery.bend as G
import ../reader/Flow.bend as F
import ../navigation/Layout.bend as L
import ../navigation/History.bend as H
import ../redraw/Check.bend as Q
import ../../../UniiBots/native/window/Png.bend as PNG
import bend-kit-url@0.4.1.0/url.bend as U

def article() -> String:
  "<!doctype html><head><style>body{margin:0;background:#faf8ef;color:#183a31;font-size:18px;line-height:28px}"
    ++ "nav{display:flex;justify-content:space-between;align-items:center;background:#143d32;padding:14px 30px}"
    ++ "nav a{font-size:14px;line-height:30px;color:#fffdf2;text-decoration:none}.logo{font-size:25px;color:#e2fa77}"
    ++ "a{color:#006a56;font-weight:700}p,h1{margin:0}.cap{font-size:12px;line-height:18px;font-weight:bold;color:#52675d;padding:32px 36px 10px}"
    ++ "h1{font-size:44px;line-height:52px;padding:0 36px 14px}.blue{color:#007866}.lead{padding:0 36px 23px;font-size:20px;line-height:31px}"
    ++ ".note{margin:0 36px;padding:16px 20px;background:#e0eeaf;font-size:17px;line-height:26px}"
    ++ ".body{padding:21px 36px 0}.tag{color:#a33a23}.small{font-size:14px;line-height:22px;color:#546960;padding:25px 36px}"
    ++ "</style></head><body><nav><a href='/' class='logo'>Vereda</a><a href='/guias'>Guias de campo</a><a href='/mapa'>Mapa</a></nav>"
    ++ "<p class='cap'>CADERNO DE CAMPO &nbsp; / &nbsp; 03 &nbsp; · &nbsp; BONITO, MS</p>"
    ++ "<h1>O som da <span class='blue'>água clara</span></h1>"
    ++ "<p class='lead'>No <a href='/rio'>rio Formoso</a>, a correnteza é tão suave que dá para ouvir o <strong>canto dos pássaros</strong> mesmo com os ouvidos perto da água.</p>"
    ++ "<p class='note'><strong>Olhe de perto.</strong> Os pontos dourados entre as pedras são <a href='/peixes'>piraputangas</a>. Repare nas caudas avermelhadas.</p>"
    ++ "<p class='body'>Depois da curva, a <strong>mata ciliar</strong> cobre as margens. Siga pelo <a href='/caminho'>caminho das figueiras</a> até o encontro dos rios.</p>"
    ++ "<p class='small'><strong class='tag'>PRÓXIMA LEITURA</strong> &nbsp; / &nbsp; <a href='/nascentes'>Onde nascem os rios do Cerrado</a></p></body>"

def open(raw: String, cfg: B.Config) -> B.State:
  data = Html.read(U.Abs{"https","vereda.test",443,"/campo"},raw)
  Flex.open("https://vereda.test/campo",data,cfg)

def lines(l: L.Layout) -> List<&2,F.Line>:
  L.Layout{F.Page{x,h,rows},bs,n} = l
  rows

def same_line(rows: List<&2,F.Line>, words: List<String>, +y: U32) -> Bool:
  match rows words:
    case Nil{} Nil{}: True{}
    case F.Line{b,c,text} <> rest word <> tail:
      U32.is_eq(y,b) && String.eq(text,word) && same_line(rest,tail,y)
    case _ _: False{}

def match_tail(rows: List<&2,F.Line>, +y: U32) -> Bool:
  match rows:
    case F.Line{b,c,"Fim"} <> rest:
      (b > y : U32) && same_line(rest,[".","azul",",","rio"],y)
    case _: False{}

def joined(rows: List<&2,F.Line>) -> Bool:
  match rows:
    case F.Line{+y,a,"Um"} <> rest:
      match_tail(List.reverse(&2,F.Line,rest),y)
    case _: False{}

def hit(+layout: L.Layout, id: U32, +x: U32, +y: U32, w: F32) -> Bool:
  +left = U32.to_f32(x)
  +top = U32.to_f32((52 + y : U32))
  U32.is_eq(L.link_at(layout,left,top,0),id)
    && U32.is_zero(L.link_at(layout,(left - 1.0 : F32),top,0))
    && U32.is_zero(L.link_at(layout,(left + w : F32),top,0))

def edges(xs: List<&2,L.Box>, +layout: L.Layout, n: U32) -> Bool:
  match xs:
    case Nil{}: (n > 1 : U32)
    case L.Box{1,to,y,w,x,h} <> rest: hit(layout,1,x,y,w) && edges(rest,layout,(n + 1 : U32))
    case _: False{}

def on_one_line(rows: List<&2,F.Line>) -> Bool:
  match rows:
    case F.Line{y,a,"texto"} <> F.Line{+b,c,"no"} <> tail:
      (b > y : U32) && same_line(tail,["meio","."],b)
    case _: False{}

def gallery(xs: List<&2,Photo.Slot>, rows: List<&2,F.Line>, +layout: L.Layout) -> Bool:
  match xs rows:
    case Photo.Slot{Photo.Asset{src,24,24,bg},+x,+y} <> Photo.Slot{Photo.Asset{u,24,24,b},+right,+t} <> Nil{} F.Line{top,a,"A"} <> tail:
      (x > 0 : U32) && (right > x : U32) && U32.is_eq(y,t) && (top < y + 24 : U32)
        && Flex.hit(layout,x,y,1) && Flex.hit(layout,(x + 24 : U32),y,0) && Flex.hit(layout,right,t,0)
    case _ _: False{}

def flow(+cfg: B.Config) -> IO(Unit):
  sample = open("<body><p>Um <strong>rio</strong>, <a href='/azul'>azul</a>.<br>Fim</p></body>",cfg)
  mixed = open("<style>body,p{margin:0}p{width:76px;font-size:16px;line-height:22px}</style><p>texto no<strong>meio</strong>.</p>",cfg)
  do IO<Unit>:
    Q.assert(joined(lines(I.layout(sample))),"unstyled inline text, punctuation or br")
    Q.assert(on_one_line(lines(I.layout(mixed))),"word split across style boundary")

def targets(+cfg: B.Config, fs: F.Fonts) -> IO(Unit):
  +wrap = open("<style>body,p{margin:0}p{padding:12px;text-align:center}</style><p>Leia <a href='/longo'>o roteiro das nascentes e das trilhas do sul</a> agora.</p>",cfg)
  +narrow = I.layout(B.resized(wrap,B.Config{"",fs,170,508,2}))
  Q.assert(Nat.is_eq(List.length(&2,L.Box,L.links(I.layout(wrap))),1n) && edges(L.links(narrow),narrow,0),"wrapped link hit boxes")

def probe(+cfg: B.Config, fs: F.Fonts) -> IO(Unit):
  +keys = open("<body><p>Leia <a href='/a'>um <b>bom</b> livro</a> e <a href='/a'>outro</a>.</p></body>",cfg)
  do IO<Unit>:
    flow(cfg)
    targets(cfg,fs)
    Q.assert(U32.is_eq(L.count(I.layout(keys)),2),"anchor identity across nested elements")
    +one : B.State <- T.batch([Key{9,True{}}],keys,cfg)
    two : B.State <- T.batch([Key{9,True{}}],one,cfg)
    Q.assert(U32.is_eq(H.focus(T.history(one)),1) && U32.is_eq(H.focus(T.history(two)),2),"tab order")
    IO.print("PASS inline flow, wrapping, punctuation, link boundaries and Tab")

def lines_after_first(xs: List<&2,F.Line>) -> List<&2,F.Line>:
  match xs:
    case x <> tail: tail
    case Nil{}: []

# 24 px slots have 32 px source trees, five levels including the 2x2 leaf.
def tiles(xs: List<&2,Photo.Slot>) -> List<&2,G.Entry>:
  match xs:
    case Photo.Slot{k,x,y} <> rest: G.prepare(k,x,y,Some{I.pattern(4n)}) <> tiles(rest)
    case Nil{}: []

def scroll(+cfg: B.Config, +fs: F.Fonts) -> IO(Unit):
  +s = open("<style>body,p{margin:0;line-height:24px}footer{display:flex;height:630px}</style><body><p>Antes</p>"
    ++ "<p>A <a href='/alvo'><img width='24' height='24' src='/a.png' alt='a'></a> <strong>e</strong> "
    ++ "<img width='24' height='24' src='/b.png' alt='b'>.</p><footer>Fim</footer></body>",cfg)
  +ready = I.inject(s,tiles(I.slots(s)))
  do IO<Unit>:
    Q.assert(gallery(I.slots(s),lines_after_first(lines(I.layout(s))),I.layout(s)),"inline images")
    +next : B.State <- B.control(T.page(ready),Scroll{240.0,300.0,0.0,(0.0 - 42.0 : F32)},cfg,False{})
    cache : V.Frame <- IO.pure(V.Frame,Bench.draw(ready,fs,[]))
    got : Image = T.pixels(I.advance(ready,next,fs,cache))
    ref : Image = T.pixels(V.draw(next,fs,2,1600,1120,False{},[]))
    Q.assert(V.reuse(ready,next),"cache invalidated")
    Q.assert((H.scroll(T.history(next)) > 0.0 : F32),"stationary page")
    Q.assert(U32.is_zero(Q.diff(11n,got,ref,0,0,1600,1120)),"cached scroll")
    IO.print("PASS linked images, baseline and cached scroll pixels")

def main() -> IO(Unit):
  do IO<Unit>:
    +fs : F.Fonts <- F.prepared("build/reader/")
    +cfg : B.Config = B.Config{"",fs,800,508,2}
    +s : B.State <- IO.pure(B.State,open(article(),cfg))
    PNG.Png.save("build/inline/article.png",T.image(s,fs),2048,1600,1120)
    narrow : B.State = B.resized(s,B.Config{"",fs,380,820,2})
    PNG.Png.save("build/inline/narrow.png",T.pixels(V.draw(narrow,fs,2,760,1744,True{},[])),2048,760,1744)
    probe(cfg,fs)
    scroll(cfg,fs)
