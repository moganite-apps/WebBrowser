# Windowless two-image fixture, responsive site check and saved layout replay.
import Base
import ./BackgroundCheck.bend as Prior
import ./Photo.bend as T
import ./PhotoScrollCheck.bend as Photos
import ./StyleBench.bend as Draw
import ./SvgReplay.bend as Replay
import ./MediaBench.bend as M
import ./ImageCheck.bend as I
import ./Browser.bend as B
import ./BrowseCheck.bend as Test
import ../navigation/Layout.bend as L
import ../reader/Flow.bend as F
import ../redraw/Check.bend as Q
import ../../../UniiBots/native/window/Png.bend as PNG

def mountains() -> String:
  "<svg viewBox='0 0 480 180'><rect width='480' height='180' fill='#f4d89e'/>"
    ++ "<circle cx='387' cy='57' r='34' fill='#f27b4b'/>"
    ++ "<path fill='#cf8547' d='M230 180L367 91L403 109L455 72L480 82V180Z'/>"
    ++ "<path fill='#4c8373' d='M0 151L91 131L185 166L292 102L345 127L390 112L480 143V180H0Z'/>"
    ++ "<path fill='#164b4b' d='M0 163L58 152L178 180L253 147L323 165L420 120L480 112V180H0Z'/></svg>"

def compass() -> String:
  "<svg viewBox='0 0 64 64'><circle cx='32' cy='32' r='30' fill='#174c49'/>"
    ++ "<path fill='#ffdc9b' d='M46 13L38 37L18 51L26 27Z'/><path fill='#fa8059' d='M46 13L38 37L26 27Z'/></svg>"

def example() -> String:
  "<!doctype html><style>body{margin:24px auto;max-width:480px;color:#163f40;font-size:17px}"
    ++ "header{width:480px;height:180px;box-sizing:border-box;padding:26px;background-color:#f4d89e;"
    ++ "background-image:url(serra.svg);background-position:center;background-size:480px 180px}"
    ++ "h1{margin:8px 0;font-size:38px;line-height:44px}p{margin:0;font-size:16px;line-height:24px}"
    ++ "section{background-color:#e8f1ea;background-image:url(rosa.svg);background-position:94% center;"
    ++ "background-size:64px 64px;padding:22px 24px;margin-top:16px}h2{font-size:22px;margin:0 0 6px}"
    ++ "a{color:#164f4e}article{margin:26px 0}</style><body>"
    ++ "<header><p>GUIA DE CAMPO</p><h1>Serra do Mar</h1><p>Uma trilha pela Mata Atlântica</p></header>"
    ++ "<section><h2>Caminho da serra</h2><p>6,4 km · 2 horas · Circular</p></section>"
    ++ "<article><h2>Entre a mata e o mar</h2><p>O caminho começa na sombra das árvores e termina no mirante, com o litoral à vista.</p></article>"
    ++ "<a href='/mapa'>Ver o mapa da trilha</a></body>"

def local(url: String, +fs: F.Fonts) -> IO(Unit):
  +cfg : B.Config = B.Config{"build/bg/Rede",fs,544,508,2}
  do IO<Unit>:
    typed : B.State <- Test.batch([Text{url},Key{13,True{}}],B.initial(cfg),cfg)
    +s : B.State <- Test.wait(2000n,typed,cfg)
    +ready : B.State <- I.wait(1200n,B.pending(s),s,cfg)
    Q.assert(U32.is_eq(I.revision(ready),2) && M.same_links(L.links(I.layout(ready)),L.links(I.layout(s))),"two loaded assets and stable links")
    PNG.Png.save("build/layer/guide.png",Test.pixels(M.paint(ready,fs,544)),2048,1088,1120)
    IO.print("PASS two real local SVG requests, integrated paint and capture")

def fitted(xs: List<&2,T.Slot>, cover: Bool) -> Bool:
  match xs:
    case T.Slot{T.Fitted{url,320,180,bg,mode,3005000,3005000,em},x,y} <> Nil{}:
      U32.is_eq(Bool.to_u32(mode),Bool.to_u32(cover))
    case _: False{}

# Keep the URL and box size fixed while only the media rule changes.
def responsive_html() -> String:
  "<style>header{width:320px;height:180px;background:no-repeat center / CoNtAiN url(serra.svg);"
    ++ "background-size:cover 20px}@media (min-width:1001px){header{background-size:COVER}}</style>"
    ++ "<body><header><a href='/trail'>Map</a></header>" ++ Draw.paragraphs(18n,"A") ++ "</body>"

def resize(+s: B.State, +cfg: B.Config, mode: Bool, rev: U32) -> IO(B.State):
  +b = B.resized(s,cfg)
  do IO<B.State>:
    +next : B.State <- I.wait(1200n,B.pending(b),b,cfg)
    Q.assert(fitted(I.slots(next),mode) && U32.is_eq(I.revision(next),rev),"responsive mode or cache")
    Q.assert(M.same_links(L.links(I.layout(b)),L.links(I.layout(next))),"image shifted links")
    return next

def responsive(url: String, +fs: F.Fonts) -> IO(Unit):
  +cfg = Prior.site_config(fs,800)
  do IO<Unit>:
    typed : B.State <- Test.batch([Text{url},Key{13,True{}}],B.initial(cfg),cfg)
    s : B.State <- Test.wait(2000n,typed,cfg)
    +a : B.State <- resize(s,cfg,False{},1)
    b : B.State <- resize(a,Prior.site_config(fs,1001),True{},2)
    c : B.State <- resize(b,cfg,False{},2)
    Q.assert(M.same_links(L.links(I.layout(a)),L.links(I.layout(c))),"round trip changed links")
    Photos.sample(a,fs,1600,1120,2,Photos.roundtrip(14.0))
    IO.print("PASS responsive size, mixed case, invalid pair, cache, links and 32 frames")

def run(args: List<String>) -> IO(Unit):
  match args:
    case _ <> "fluid" <> Nil{}: IO.write(responsive_html())
    case _ <> "responsive" <> url <> Nil{}:
      do IO<Unit>:
        fs : F.Fonts <- F.prepared("build/reader/")
        responsive(url,fs)
    case _ <> "html" <> Nil{}: IO.write(example())
    case _ <> "serra" <> Nil{}: IO.write(mountains())
    case _ <> "rosa" <> Nil{}: IO.write(compass())
    case _ <> "local" <> url <> Nil{}:
      do IO<Unit>:
        fs : F.Fonts <- F.prepared("build/reader/")
        local(url,fs)
    case _ <> "site" <> url <> Nil{}:
      do IO<Unit>:
        fs : F.Fonts <- F.prepared("build/reader/")
        Prior.site(url,fs)
    case _ <> name <> mode <> Nil{}:
      do IO<Unit>:
        fs : F.Fonts <- F.prepared("build/reader/")
        Replay.saved(Bool.pick(String,String.eq(name,"current"),"current","prior"),fs,String.eq(mode,"dump"))
    case _: IO.die(Unit,1,"expected fluid, responsive URL, html, serra, rosa, local URL, site URL or prior/current dump/time")

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    run(args)
