# Worker-only checks with no network or window.
import Base
import ./Cascade.bend as C
import ./StyledHtml.bend as H
import ./Sheets.bend as X
import ./CssCheck.bend as CSS
import ./SheetsCheck.bend as External
import ../redraw/Check.bend as Q
import bend-kit-url@0.4.1.0/url.bend as U

def color(css: String, nodes: List<&2,C.Node>) -> U32:
  C.get(C.collect(C.parse(css),nodes),"color",0)

def hit(selector: String, nodes: List<&2,C.Node>) -> Bool:
  U32.is_eq(color(selector ++ "{color:blue}",nodes),255)

def rejected(xs: List<&2,String>) -> Bool:
  match xs:
    case Nil{}: True{}
    case s <> tail:
      Nat.is_eq(List.length(&2,C.Rule,C.unsorted(s ++ "{color:red}")),0n) && rejected(tail)

def relations() -> IO(Unit):
  +a : C.Node = C.Node{"a","go",["open","side"],True{}}
  +li : C.Node = C.Node{"li","",["selected"],False{}}
  +nav : C.Node = C.Node{"nav","sidenav",[],False{}}
  +gap : C.Node = C.Node{"div","",[],False{}}
  +path : List<&2,C.Node> = [a,li,gap,nav]
  do IO<Unit>:
    Q.assert(hit("#sidenav li.selected > a",path) && hit("nav>div >li> a",path),"descendant and child")
    Q.assert(Bool.not(hit("nav > li a",path)) && Bool.not(hit("li > a",[a,gap,li])),"skip no parent")
    Q.assert(hit("nav > div a",[a,gap,gap,nav]),"retry complete parent chain")
    Q.assert(Bool.not(hit("nav > div > a",[a,gap,gap,nav])),"anchor rightmost chain")
    Q.assert(hit("A.side#go:any-link.open",path) && hit("*.open.side",path),"same element")
    Q.assert(Bool.not(hit(".Open.side",path)) && Bool.not(hit("#Go",path)),"case-sensitive names")
    Q.assert(Bool.not(hit(".selected.open",path)) && Bool.not(hit("a:link.open",[C.Node{"a","",["open"],False{}}])),"missing class or href")
    Q.assert(hit(".ação.--ok._2",[C.Node{"p","",["--ok","_2","ação"],False{}}]),"class identifiers")
    Q.assert(rejected(["> a","a >","a >> b","a> >b",".","li..item","a#","#a#b",".1x","a>b>c>d>e"]),"malformed or oversized selector")
    Q.assert(rejected([".open:hover","a:visited","a:link:hover","a + b","a~b","[href]","a::before"]),"unsupported selector")

def specificity() -> IO(Unit):
  +node : C.Node = C.Node{"a","go",["a","b"],True{}}
  do IO<Unit>:
    Q.assert(U32.is_eq(color(".a.b{color:blue}a.a{color:red}",[node]),255),"two classes beat tag and class")
    Q.assert(U32.is_eq(color(".a.b{color:red}.a:link{color:blue}",[node]),255),"same rank uses later rule")
    Q.assert(U32.is_eq(color("#go{color:blue}.a.a.a.a.a.a.a.a.a.a.a.a.a.a.a.a.a{color:red}",[node]),255),"ID outranks repeated classes")
    Q.assert(U32.is_eq(color(".a.b{color:blue!important}#go.a:link{color:red}",[node]),255),"importance")

def external() -> IO(Unit):
  +u : U.Abs = U.Abs{"https","site.test",443,"/"}
  +body = "<body><nav id='sidenav'><ul><li class='selected'><a class='here' href='/'>One</a>"
    ++ "<span><a href='/two'>Two</a></span></li></ul></nav>"
    ++ "<p class='icon panel_information notice'>Info</p><p class='panel_information'>Plain</p></body>"
  +css : String = "#sidenav li.selected > a{color:#000;font-weight:700}.panel_information.icon{padding:10px 10px 10px 60px}"
  page = H.parse(u,"<link rel='stylesheet' href='/site.css'>" ++ body)
  +actual = H.render(page,[X.Sheet{"https://site.test/site.css",C.unsorted(css)}])
  expected = H.read(u,"<style>.here{color:#000;font-weight:700}.notice{padding:10px 10px 10px 60px}</style>" ++ body)
  do IO<Unit>:
    Q.assert(String.eq(actual,expected) && Bool.not(String.eq(actual,H.read(u,body))),"external sheet and nested link")
    Q.assert(String.eq(H.read(u,"<style>" ++ css ++ "</style>" ++ body),actual),"embedded sheet")

def main() -> IO(Unit):
  do IO<Unit>:
    CSS.main()
    External.main()
    relations()
    specificity()
    external()
    IO.print("PASS compound selectors, child chains, specificity and external worker output")
