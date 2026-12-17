# This worker owns all CSS requests. Never follow an unchecked redirect.
import Base
import bend-kit-http@0.45.1.6/http.bend as Http
import bend-kit-http@0.45.1.6/pure.bend as P
import bend-kit-url@0.4.1.0/url.bend as U
import ./Address.bend as A
import ./Cascade.bend as C
import ./Sheets.bend as X
import ./StyledHtml.bend as H

type Step is Data:
  Next{url: U.Abs}
  End{rules: List<&2,C.Rule>}

def css(base: U.Abs, ok: Bool, response: P.Res) -> Step:
  match ok:
    case True{}: End{C.linked(base,P.text(response))}
    case False{}: End{[]}

def sized(base: U.Abs, code: U32, +hs: Map<&2,List<&2,String>>, data: P.Body & U32) -> Step:
  (body,n) = data
  mime = String.trim(U.abs.fst(U.take_to(String.to_lower(P.header(hs,"content-type")),59)))
  css(base,String.eq(mime,"text/css") && (n <= 131072 : U32),P.Res{code,hs,body})

def redirect(dest: Maybe<&2,U.Abs>) -> Step:
  match dest:
    case None{}: End{[]}
    case Some{url}: Next{url}

def status(+url: U.Abs, r: P.Res, move: Bool) -> Step:
  match r move:
    case P.Res{code,hs,body} True{}:
      redirect(X.checked(url,A.resolve(url,P.header(hs,"location"))))
    case P.Res{200,hs,body} _: sized(url,200,hs,P.length(body))
    case _ _: End{[]}

def result(url: U.Abs, r: Result<&1,&1,P.Err,P.Res>) -> Step:
  match r:
    case Done{P.Res{+code,hs,body}}:
      status(url,P.Res{code,hs,body},P.redirect.code(code))
    case Fail{e}: End{[]}

def fetch(left: Nat, step: Step) -> IO(List<&2,C.Rule>):
  match left step:
    case _ End{rs}: IO.pure(List<&2,C.Rule>,rs)
    case 0n _: IO.pure(List<&2,C.Rule>,[])
    case 1n+n Next{+url}:
      headers = P.set(P.set(P.empty(),"accept","text/css"),"user-agent","WebBrowser/0.3")
      do IO<List<&2,C.Rule>>:
        r : Result<&1,&1,P.Err,P.Res> <- Http.fetch.how("GET",A.show(url),headers,P.from_string(""),2000,P.ModeManual{})
        fetch(n,result(url,r))

def load(xs: List<&2,String>, +origin: U.Abs, +acc: List<&2,X.Sheet>) -> IO(List<&2,X.Sheet>):
  match xs:
    case Nil{}: IO.pure(List<&2,X.Sheet>,acc)
    case +url <> rest:
      do IO<List<&2,X.Sheet>>:
        +rs : List<&2,C.Rule> <- fetch(3n,redirect(X.checked(origin,A.address(url))))
        more : List<&2,X.Sheet> = Bool.pick(List<&2,X.Sheet>,List.is_empty(&2,C.Rule,rs),acc,X.Sheet{url,rs} <> acc)
        load(rest,origin,more)

def deliver(url: U.Abs, rows: String) -> IO(Unit):
  match rows:
    case SNil{}: IO.print("Sem novos estilos.")
    case text: IO.print("OK\t" ++ A.show(url) ++ "\n" ++ text)

def output(url: U.Abs, page: H.Page, sheets: List<&2,X.Sheet>) -> IO(Unit):
  match sheets:
    case Nil{}: deliver(url,H.embedded(page))
    case s <> rest: IO.print("OK\t" ++ A.show(url) ++ "\n" ++ H.render(page,s <> rest))

def start(dest: Maybe<&2,U.Abs>, raw: String) -> IO(Unit):
  match dest:
    case None{}: IO.print("Endereço inválido.")
    case Some{+url}:
      +page = H.parse(url,raw)
      do IO<Unit>:
        sheets : List<&2,X.Sheet> <- load(H.requests(page),url,[])
        output(url,page,sheets)

def run(input: String & String) -> IO(Unit):
  (url,raw) = input
  start(A.address(url),raw)
