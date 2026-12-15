# Exercise the real helper protocol, layout, hit testing, Metal/CPU painting
# and cached history with an original document. No network unless 'live'.
import Base
import ./Style.bend as S
import ../reader/Paint.bend as R
import ./Browser.bend as B
import ./BrowseCheck.bend as Test
import ./Content.bend as C
import ./StyledHtml.bend as Html
import ./View.bend as V
import ../navigation/Pages.bend as D
import ../navigation/History.bend as H
import ../navigation/Layout.bend as L
import ../navigation/SessionCheck.bend as Click
import ../navigation/Mobile.bend as Pixel
import ../reader/Flow.bend as F
import ../redraw/Check.bend as Q
import ../../../UniiBots/native/window/Png.bend as PNG
import bend-kit-url@0.4.1.0/url.bend as U

def article() -> String:
  "<!doctype html><head><style>body{background:#f5f2e8;color:#123a38;max-width:640px;margin:36px auto;padding:0 24px;line-height:1.55}"
    ++ "h1{font-size:46px;line-height:1.2; margin:18px 0}p{font-size:18px;margin:16px 0}"
    ++ ".label{color:white;background:#124440;font-size:12px;font-weight:700;padding:10px 16px;margin:0}"
    ++ "#next{text-align:right;text-decoration:none;font-weight:bold;color:#952907;font-size:20px;margin-top:24px}"
    ++ ".hide{display:none}blockquote{font-size:22px;background:#dbe9d8;padding:18px 24px;margin:20px 0}"
    ++ "</style></head><body><p class='label'>CADERNO DE CAMPO   /   01</p><h1>O ritmo das marés</h1>"
    ++ "<p class='hide'>Ignore this hidden paragraph <a href='/hidden'>and link</a></p>"
    ++ "<p>Às seis da manhã, a maré baixa revela caminhos entre as pedras. Quando o sol se põe, a água apaga as pegadas.</p>"
    ++ "<blockquote style='color:#204a3f'>A praia muda de forma duas vezes por dia.</blockquote>"
    ++ "<a id='next' href='/two'>Próxima leitura</a></body>"

def layout(s: B.State) -> L.Layout:
  B.State{B.Page{m,i,l,r,u},mode,c} = s
  l

def position(xs: List<&2,L.Box>, +l: L.Layout, +scale: F32) -> IO(List<Event>):
  match xs:
    case L.Box{1,to,+y,+width,+x,+h} <> Nil{}:
      +left = U32.to_f32(x)
      +top = U32.to_f32((y + L.bar() : U32))
      do IO<List<Event>>:
        Q.assert((x > 400 : U32) && (h > 20 : U32),"CSS alignment or line height")
        Q.assert(U32.is_eq(L.link_at(l,left,top,0),1) && U32.is_zero(L.link_at(l,(left - 1.0 : F32),top,0)),"left edge")
        Q.assert(U32.is_zero(L.link_at(l,(left + width : F32),top,0)) && U32.is_zero(L.link_at(l,left,(top + U32.to_f32(h) : F32),0)),"bottom right")
        return Click.click(((left + 4.0) * scale : F32),((top + 5.0) * scale : F32))
    case _: IO.die(List<Event>,1,"wrong link count")

def render(+s: B.State, +fs: F.Fonts, +u: U32, +w: U32, +h: U32, +path: String) -> IO(Unit):
  +cold = Test.pixels(V.draw(s,fs,u,w,h,False{},[]))
  +warm = Test.pixels(V.draw(s,fs,u,w,h,True{},[]))
  do IO<Unit>:
    Q.assert(U32.is_zero(Q.diff(6n+R.depth(w,h),cold,warm,0,0,w,h)),"raster mismatch " ++ path)
    Q.assert(Bool.not(U32.is_eq(Pixel.pixel(6n+R.depth(w,h),warm,(100 * u : U32),(92 * u : U32)),
      Pixel.pixel(6n+R.depth(w,h),warm,(10 * u : U32),(92 * u : U32)))),"missing block background")
    PNG.Png.save(path,warm,U32.shln(1,6n+R.depth(w,h)),w,h)

def repeated(xs: List<&2,C.Block>) -> Bool:
  match xs:
    case C.Block{a,x} <> C.Block{+b,y} <> C.Block{+c,z} <> Nil{}:
      String.eq(S.show(a),S.show(b)) && Bool.not(String.eq(S.show(b),S.show(c)))
    case _: False{}

def valid(reply: C.Reply) -> Bool:
  match reply:
    case C.Loaded{url,C.Styled{body,rows}}: repeated(rows)
    case _: False{}

def siblings() -> Bool:
  html : String = "<body><p style='color:blue'>A</p><p style='color:blue'>B</p><p style='color:red'>C</p></body>"
  data = Html.read(U.Abs{"https","site.test",443,"/"},html)
  valid(C.decode(String.lines("OK\thttps://site.test/\n" ++ data)))

def boxes(xs: List<&2,L.Box>, +layout: L.Layout, +n: U32) -> Bool:
  match xs:
    case Nil{}: (n > 1 : U32)
    case L.Box{1,to,y,width,x,height} <> tail:
      U32.is_eq(L.link_at(layout,U32.to_f32(x),U32.to_f32((y + 52 : U32)),0),1)
        && boxes(tail,layout,(n + 1 : U32))
    case _: False{}

def wrapped(+cfg: B.Config) -> Bool:
  src : String = "<body><a href='/next' style='display:block;text-align:center;font-size:24px;width:150px'>A long link with many words to wrap</a></body>"
  data = Html.read(U.Abs{"https","site.test",443,"/"},src)
  r = C.decode(String.lines("OK\thttps://site.test/\n" ++ data))
  +l = layout(B.land(r,Test.page(B.initial(cfg)),H.start(),cfg,False{}))
  boxes(L.links(l),l,0)

def offline(+fs: F.Fonts, +cfg: B.Config) -> IO(Unit):
  +one : String = "https://site.test/one"
  +two : String = "https://site.test/two"
  +data = Html.read(U.Abs{"https","site.test",443,"/one"},article())
  +r = C.decode(String.lines("OK\t" ++ one ++ "\n" ++ data))
  +next = C.decode(String.lines("OK\t" ++ two ++ "\nP\tFim"))
  saved = B.land(next,Test.page(B.initial(cfg)),H.visit(H.start(),D.Web{two}),cfg,False{})
  +s = B.land(r,Test.page(saved),H.visit(H.start(),D.Web{one}),cfg,False{})
  +narrow = B.resized(s,B.Config{"",fs,380,508,1})
  do IO<Unit>:
    Q.assert(siblings(),"sibling cache")
    Q.assert(wrapped(cfg),"wrapped link with multiple inline declarations")
    Q.assert(Bool.not(String.contains(data,"hidden")) && String.starts_with(data,"CSS\t"),"display none")
    Q.assert((L.count(layout(s)) > 0 : U32),"missing layout")
    events : List<Event> <- position(L.links(layout(s)),layout(s),2.0)
    +target : B.State <- Test.batch(events,s,cfg)
    Q.assert(String.eq(B.current(Test.page(target)),two),"click styled link")
    +back : B.State <- Test.batch(Click.click(56.0,52.0),target,cfg)
    Q.assert(String.eq(B.current(Test.page(back)),one) && U32.is_eq(H.focus(Test.history(back)),1),"restore styled page")
    render(s,fs,2,1600,1120,"build/web/style.png")
    render(narrow,fs,1,380,560,"build/web/style-narrow.png")
    IO.print("PASS hidden subtree, shifted hit boxes, click, Back, reflow, 1x and 2x pixels")

def live(+address: String, path: String, +cfg: B.Config, fs: F.Fonts) -> IO(Unit):
  do IO<Unit>:
    s : B.State <- B.enter(Test.page(B.initial(cfg)),address,cfg,False{})
    +doc : B.State <- Test.wait(2000n,s,cfg)
    Q.assert(Test.read_only(doc),"load " ++ address)
    PNG.Png.save(path,Test.image(doc,fs),2048,1600,1120)
    IO.print("PASS " ++ B.current(Test.page(doc)))

def run(args: List<String>, +fs: F.Fonts, +cfg: B.Config) -> IO(Unit):
  match args:
    case _ <> "live" <> Nil{}:
      do IO<Unit>:
        live("example.com","build/web/example.png",cfg,fs)
        live("www.w3.org/MarkUp/Guide/","build/web/guide.png",cfg,fs)
    case _: offline(fs,cfg)

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    +fs : F.Fonts <- F.prepared("build/reader/")
    run(args,fs,B.Config{"build/web/Rede",fs,800,508,2})
