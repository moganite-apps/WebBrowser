# Windowless replay. The same DOM can also be styled with one class
# per rule, giving an independent reference on the previous renderer.
import Base
import ./GridBench.bend as Grid
import ./Browser.bend as B
import ./ImageCheck.bend as I
import ./StyleBench.bend as Bench
import ./BrowseCheck.bend as Test
import ./SvgPageCheck.bend as Page
import ./View.bend as V
import ../navigation/Layout.bend as L
import ../reader/Flow.bend as F
import ../redraw/Timing.bend as M
import ../redraw/Check.bend as Q
import ../../../UniiBots/native/window/Png.bend as PNG

def card(tone: String, place: String, name: String, copy: String, route: String) -> String:
  "<article class='trip " ++ tone ++ "'><p class='label'>" ++ place ++ "</p><h2>" ++ name
    ++ "</h2><p>" ++ copy ++ "</p><a class='see' href='/" ++ route ++ "'>Ver roteiro</a></article>"

def theme(+plain: Bool) -> String:
  Bool.pick(String,plain,".mast","#guia.mast") ++ "{background:#193e36;color:#fff}"
    ++ Bool.pick(String,plain,".active","nav > a.active:link") ++ "{color:#e0f38f;font-weight:bold}"
    ++ Bool.pick(String,plain,".hero","header.hero.compact") ++ "{padding:18px 24px 16px}"
    ++ Bool.pick(String,plain,".trip","#rotas > article.trip") ++ "{padding:16px;gap:8px}"
    ++ Bool.pick(String,plain,".lagoon",".trip.lagoon") ++ "{background:#c9e9df}"
    ++ Bool.pick(String,plain,".sand",".trip.sand") ++ "{background:#f9e6bc}"
    ++ Bool.pick(String,plain,".clay",".trip.clay") ++ "{background:#ffd5c2}"
    ++ Bool.pick(String,plain,".leaf",".trip.leaf") ++ "{background:#e1ecbd}"
    ++ Bool.pick(String,plain,".sky",".trip.sky") ++ "{background:#dbe6ff}"
    ++ Bool.pick(String,plain,".grape",".trip.grape") ++ "{background:#eadcf1}"
    ++ Bool.pick(String,plain,".see","main.trails>article.trip>a:link.see") ++ "{color:#183e36;font-weight:bold}"

def themed(css: String) -> String:
  "<style>body{margin:0;background:#fcfaf3;color:#19332e;font-size:15px;line-height:20px}"
    ++ "h1,h2,p,a{margin:0}a{font-size:14px;color:#56736c}nav{display:flex;align-items:center;"
    ++ "justify-content:space-between;padding:12px 24px}.logo{font-size:23px;line-height:30px;font-weight:bold}"
    ++ ".label{font-size:12px;line-height:16px;font-weight:bold}header{display:flex;flex-direction:column}"
    ++ "h1{font-size:34px;line-height:42px}h2{font-size:23px;line-height:28px}"
    ++ "main{display:grid;grid-template-columns:repeat(auto-fit,minmax(210px,1fr));gap:12px;padding:0 24px}"
    ++ "article{display:flex;flex-direction:column}" ++ css ++ "</style>"
    ++ "<body><nav id='guia' class='mast'><p class='logo'>Atlas</p><a class='active' href='/br'>Brasil</a></nav>"
    ++ "<header class='compact hero'><h1>Brasil de perto</h1><p>Seis paradas para um fim de semana.</p></header>"
    ++ "<main class='trails' id='rotas'>"
    ++ card("clay","01   /   PERNAMBUCO","Olinda","Casas coloridas e vistas do mar no Alto da Sé.","olinda")
    ++ card("lagoon","02   /   MATO GROSSO DO SUL","Bonito","Flutuação nas águas claras do Rio da Prata.","bonito")
    ++ card("sky","03   /   MINAS GERAIS","Ouro Preto","Igrejas e ateliês ao longo das ladeiras de pedra.","ouro-preto")
    ++ card("sand","04   /   BAHIA","Lençóis","Cachoeiras e trilhas na Chapada Diamantina.","lencois")
    ++ card("grape","05   /   RIO DE JANEIRO","Paraty","Ruas de pedra entre a serra e a baía.","paraty")
    ++ card("leaf","06   /   PARÁ","Belém","Frutas e temperos nas bancas do Ver-o-Peso.","belem")
    ++ "</main></body>"

def guide(plain: Bool) -> String:
  themed(theme(plain))

def links(n: Nat) -> String:
  match n:
    case 0n: ""
    case 1n++m:
      +id = U32.show((72 - U32.from_nat(m) : U32))
      "<a class='route open' href='/map/" ++ id ++ "'>Roteiro " ++ id ++ " do Atlas</a>" ++ links(m)

def list_page(simple: Bool) -> String:
  "<style>body,a{margin:0}main{display:grid;grid-template-columns:repeat(auto-fit,minmax(248px,1fr));gap:4px}"
    ++ Bool.pick(String,simple,".route","body > main#map.routes > a.open.route:link")
    ++ "{padding:8px;line-height:20px;background:#e2edf5;color:#1b3248}</style><body>"
    ++ "<main class='routes' id='map'>" ++ links(72n) ++ "</main></body>"

def finish(dump: Bool, name: String, +s: B.State, cfg: B.Config, fs: F.Fonts, frame: V.Frame, now: Nat) -> IO(Unit):
  match dump:
    case False{}:
      do IO<Unit>:
        Q.assert(U32.is_eq(L.count(I.layout(s)),72),"missing route links")
        Page.walk(128n,s,cfg,fs,frame,0,now)
    case True{}: PNG.Png.save("build/selectors/" ++ name ++ ".png",Test.pixels(frame),2048,1600,1120)

def measure(html: String, dump: Bool, name: String, +fs: F.Fonts) -> IO(Unit):
  +cfg : B.Config = B.Config{"",fs,800,508,2}
  do IO<Unit>:
    +start : Nat <- IO.now()
    +s : B.State <- IO.pure(B.State,I.open(html,cfg))
    +ready : Nat <- IO.now()
    frame : V.Frame <- I.measured(Bench.draw(s,fs,[]))
    shown : Nat <- IO.now()
    IO.print("load " ++ U32.show(M.elapsed(ready,start)) ++ " paint " ++ U32.show(M.elapsed(shown,ready)))
    now : Nat <- IO.now()
    finish(dump,name,s,cfg,fs,frame,now)

def run(args: List<String>) -> IO(Unit):
  match args:
    case _ <> "guide" <> +name <> Nil{}:
      do IO<Unit>:
        fs : F.Fonts <- F.prepared("build/reader/")
        measure(guide(String.eq(name,"plain")),True{},name,fs)
    case _ <> "list" <> +name <> mode <> Nil{}:
      do IO<Unit>:
        fs : F.Fonts <- F.prepared("build/reader/")
        measure(list_page(String.eq(name,"simple")),String.eq(mode,"dump"),name,fs)
    case rest: Grid.run(rest)

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    run(args)
