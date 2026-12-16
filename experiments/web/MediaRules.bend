# CSS-only checks. No IO outside the test runner.
import Base
import ../reader/Article.bend as Article
import ./Style.bend as S
import ../navigation/Pages.bend as D
import ./Media.bend as M
import ./Widths.bend as W
import ./Cascade.bend as C
import ./StyledHtml.bend as H
import ./Sheets.bend as X
import ./Content.bend as B
import ./SelectorCheck.bend as Prior
import ../redraw/Check.bend as Q
import bend-kit-url@0.4.1.0/url.bend as U

def at(query: String, w: U32) -> Bool:
  M.matches(M.parse(query),w)

def color(css: String, width: U32) -> U32:
  active = C.active(C.unsorted(css),width)
  props = C.collect(List.sort(~C.Rule,~C.higher,active),[C.Node{"a","go",["tab"],True{}}])
  C.get(props,"color",0)

def bounds() -> IO(Unit):
  +hn : String = "only screen and (min-width : 300px) and (max-width : 750px)"
  +band : String = "(30em < width <= 45rem)"
  do IO<Unit>:
    Q.assert(at(hn,300) && at(hn,750) && Bool.not(at(hn,299) || at(hn,751)),"inclusive edges")
    Q.assert(at(band,481) && at(band,720) && Bool.not(at(band,480) || at(band,721)),"range")
    Q.assert(at("print, SCREEN and (width <= 1000px)",1000) && Bool.not(at("(width <= 1000px)",1001)),"screen list")
    Q.assert(at("(width > 480.5px)",481) && Bool.not(at("(min-width:480.5px)",480)),"fractional")
    Q.assert(at("(720px >= width > 480px)",720) && at("(width: 30rem)",480),"reverse and exact")
    Q.assert(Bool.not(at("print",400) || at("not screen",400) || at("(width: 50%)",400)
      || at("(width < 900px) and (hover:hover)",400) || at("(max-width:600px",400)
      || at("screen (width:400px)",400) || at("(width<=)",400)),"invalid condition")

def cascade() -> IO(Unit):
  +rules = ".tab{color:red}@media(max-width:600px){.tab{color:blue}}"
    ++ "@media print{.tab{color:green!important}}@supports(x:y){@media screen{a{color:black!important}}}"
  +nested = "a{color:red}@media screen and (min-width:400px){a{color:blue}"
    ++ "@media (max-width:600px){a{color:black!important}}} a{color:red}"
  do IO<Unit>:
    Q.assert(U32.is_eq(color(rules,600),255) && U32.is_eq(color(rules,601),16711680),"scoped rules")
    Q.assert(U32.is_eq(color(rules ++ ".tab{color:red}",380),16711680),"source order after media")
    Q.assert(U32.is_eq(color(rules ++ "#go{color:red}",380),16711680),"specificity")
    Q.assert(U32.is_zero(color(nested,400)) && U32.is_zero(color(nested,600))
      && U32.is_eq(color(nested,399),16711680) && U32.is_eq(color(nested,601),16711680),"nested bounds")
    Q.assert(U32.is_eq(color("@media print{@media screen{a{color:blue}}}a{color:red}",480),16711680),"print stays hidden")

def bad(reply: B.Reply) -> Bool:
  match reply:
    case B.Problem{why}: True{}
    case _: False{}

def response(rows: String) -> B.Reply:
  B.decode(String.lines("OK\thttps://site.test/\nMQ\n" ++ rows))

def external() -> IO(Unit):
  +u : U.Abs = U.Abs{"https","site.test",443,"/"}
  +a : String = "https://site.test/theme.css"
  +doc = H.parse(u,"<link rel=stylesheet href='/theme.css' media='(width < 600px)'>"
    ++ "<link rel=stylesheet href='/theme.css' media='(width >= 800px)'>"
    ++ "<link rel=stylesheet href='/bogus' media='print'>"
    ++ "<body><a href='/a'>One</a></body>")
  +rows = H.render(doc,[X.Sheet{a,C.unsorted("@media (min-width:420px){a{color:red}}")}])
  +equivalent = "<style media='(420px <= width < 600px), (min-width:800px)'>a{color:red}</style>"
    ++ "<body><a href='/a'>One</a></body>"
  do IO<Unit>:
    Q.assert(String.eq(String.join(H.requests(doc)," "),a),"URL fetched once")
    Q.assert(String.starts_with(rows,"MQ\n") && String.eq(rows,H.read(u,equivalent)),"link and style media")
    Q.assert(bad(response("W\t0\toops\n=")) && bad(response("W\t3\toops")),"invalid profile")
    IO.print("PASS media limits, nested rules, source order and linked conditions")

def single(reply: B.Reply) -> String:
  match reply:
    case B.Loaded{url,B.Styled{body,B.Block{s,D.TextBlock{Article.Block{role,text}}} <> Nil{}}}:
      S.show(body) ++ "\t" ++ S.show(s) ++ "\t" ++ text
    case _: ""

def decoded(raw: String) -> String:
  single(B.decode(String.lines("OK\thttps://site.test/\n" ++ raw)))

def only_base(p: W.Plan) -> Bool:
  W.Plan{points,kept} = p
  Nat.is_eq(List.length(&2,U32,points),4n) && Bool.not(W.conditional(kept))

# A rule that needs two new boundaries cannot consume the last slot
# halfway, even if its lower bound would fit.
def limits() -> IO(Unit):
  +u : U.Abs = U.Abs{"https","site.test",443,"/"}
  +body : String = "<body><p>One</p></body>"
  +css : String = "p{color:red}"
  +fixed = H.read(u,"<style>" ++ css ++ "</style>" ++ body)
  extra : String = "@media(width>100px){p{color:red}}@media(width<300px){.missing{color:blue}}"
  ignored = H.read(u,"<style>" ++ css ++ extra ++ "</style>" ++ body)
  rules = C.unsorted(css ++ "@media (400px <= width <= 750px){p{color:blue}}")
  plan = W.plan(rules,[C.Node{"p","",[],False{}}],[10,20,30,40],[])
  do IO<Unit>:
    Q.assert(only_base(plan),"no partial range")
    Q.assert(W.fits(["abc","de"],7) && Bool.not(W.fits(["abc","de"],6)),"response size includes separators")
    Q.assert(Bool.not(String.is_empty(decoded(fixed))) && String.eq(decoded(fixed),decoded(ignored)),"equivalent widths collapse")
    IO.print("PASS interval budget, payload boundary and equivalent styles")

def first_link(v: B.Variant) -> String:
  match v:
    case B.Variant{lo,s,B.Block{st,D.Anchor{D.Web{url},label}} <> rest}: url
    case _: ""

def url_at(reply: B.Reply, w: U32) -> String:
  match reply:
    case B.Loaded{url,B.Adaptive{v,vs}}: first_link(B.choose(vs,v,w))
    case _: ""

def sharing() -> IO(Unit):
  +s = S.show(S.initial())
  +header = "D\t" ++ s ++ "\nW\t0\t" ++ s ++ "\n"
  +a : String = "@0\tA\thttps://site.test/a\tSame"
  +b : String = "@0\tA\thttps://site.test/b\tSame"
  +base = header ++ a ++ "\n" ++ b ++ "\nW\t400\t" ++ s ++ "\n"
  +reply = response(base ++ ">\nR\t700")
  left = response(header ++ b ++ "\nW\t1\t" ++ s ++ "\n" ++ a ++ "\n<")
  do IO<Unit>:
    Q.assert(String.eq(String.join(W.delta([a,b],[b],""),"|"),a ++ "|<")
      && String.eq(String.join(W.delta([b],[a,b],""),"|"),">"),"same label, distinct targets")
    Q.assert(String.eq(url_at(reply,399),"https://site.test/a") && String.eq(url_at(reply,400),"https://site.test/b")
      && String.eq(url_at(reply,700),"https://site.test/a") && String.eq(url_at(left,1),"https://site.test/a"),"target after shift or restore")
    Q.assert(bad(response(header ++ "<")) && bad(response(header ++ ">")) && bad(response(base ++ "=\n>"))
      && bad(response(header ++ "@1\tP\tUnbound")) && bad(response("R\t0")),"unbound row, style or profile")
    Q.assert(bad(response(base ++ "=\nR\t400")) && bad(response(base ++ "=\nR\t500\n="))
      && bad(response("D\tbad\nW\t0\t" ++ s ++ "\n" ++ a)),"invalid definitions and aliases")
    Q.assert(String.eq(url_at(response("W\t0\t" ++ s ++ "\n" ++ s ++ "\tA\thttps://site.test/a\tA"
      ++ "\nW\t1\t" ++ s ++ "\n="),1),"https://site.test/a"),"previous width format")
    IO.print("PASS shared styles, shifted links, complete profile reuse and invalid references")

def main() -> IO(Unit):
  do IO<Unit>:
    Prior.main()
    bounds()
    cascade()
    limits()
    sharing()
    external()
