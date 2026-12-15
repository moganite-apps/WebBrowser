# No network. Exercise discovery and cascade independently of completion order.
import Base
import ./Sheets.bend as X
import ./StyledHtml.bend as H
import ./Cascade.bend as C
import ./HtmlCheck.bend as T
import ./Address.bend as A
import bend-kit-url@0.4.1.0/url.bend as U

def file(+href: String) -> String:
  "<link rel='stylesheet' href='" ++ href ++ "'>"

def queue(+url: U.Abs, html: String) -> String:
  String.join(H.requests(H.parse(url,"<!doctype html><head>" ++ html ++ "</head><body>test</body>"))," ")

def main() -> IO(Unit):
  +u : U.Abs = U.Abs{"https","site.test",443,"/news/index"}
  +a : String = "https://site.test/css/a.css"
  +b : String = "https://site.test/css/b.css"
  +first = file("../css/a.css")
  +second = file("../css/b.css")
  +inline : String = "<style>p{color:green} .gone{display:none}</style>"
  +body : String = "</head><body><p>One</p><p style='color:black'>Two</p><p class='gone'>Three</p></body>"
  +start : String = "<!doctype html><head>"
  +source = H.parse(u,start ++ first ++ inline ++ second ++ first ++ body)
  +css : List<&2,X.Sheet> = [X.Sheet{b,C.unsorted("p{color:blue}")},X.Sheet{a,C.unsorted("@charset \"utf-8\";p{color:red}")}]
  +red = H.read(u,start ++ inline ++ "<style>p{color:red}</style>" ++ body)
  +green = H.read(u,start ++ inline ++ body)
  +invalid = "<link disabled rel='stylesheet' href='no'><link rel='alternate stylesheet' href='no'>"
    ++ "<link rel='stylesheet' type='text/plain' href='no'><link rel='stylesheet' media='print' href='no'>"
    ++ "<link rel='stylesheet' integrity='123' href='no'><link rel='preload' as='style' href='no'>"
    ++ file("https://other.test/x") ++ file("http://site.test/x") ++ file("//site.test:444/x")
    ++ file("data:text/css,p{}") ++ file("file:///x") ++ "<template>" ++ first ++ "</template>"
  +jobs = queue(u,invalid ++ "<base href='/css/'><link rel='INIT\tStyleSheet' media='SCREEN' href='a.css'>"
    ++ file("a.css") ++ file("b.css") ++ file("c.css") ++ file("d.css"))
  do IO<Unit>:
    T.check(List.is_empty(&2,C.Rule,C.unsorted("h1,p,a,div,h2,b,i,span,pre{display:none}")),"partial selector group")
    T.check(String.eq(jobs,a ++ " " ++ b ++ " https://site.test/css/c.css"),"unexpected queue " ++ jobs)
    T.check(String.is_empty(queue(u,"<base href='https://other.test/'>" ++ first)),"foreign base")
    T.check(String.is_empty(T.url(X.checked(u,A.resolve(u,"//other.test/sheet")))),"foreign redirect")
    T.check(String.eq(String.join(H.requests(source)," "),a ++ " " ++ b),"deduplication")
    T.check(String.eq(H.render(source,css),red) && Bool.not(String.eq(red,green)),"duplicate order")
    T.check(String.eq(H.render(source,[]),green),"missing sheet fallback")
    T.check(String.eq(H.render(H.parse(u,start ++ first ++ inline ++ body),css),green),"later embedded sheet")
    T.check(String.eq(H.render(H.parse(u,start ++ second ++ first ++ inline ++ body),[X.Sheet{a,C.unsorted("/*")}]),green),"isolated parse")
    IO.print("PASS same origin, base, screen, opt-outs, limits, duplicates, source order, fallback and inline styles")
