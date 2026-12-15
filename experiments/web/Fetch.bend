# One URL on stdin. The window only receives a validated final address and
# bounded reader rows. No URL is passed as a shell command or local path.
import Base
import bend-kit-http@0.45.1.6/http.bend as Http
import bend-kit-http@0.45.1.6/pure.bend as P
import bend-kit-url@0.4.1.0/url.bend as U
import ./Address.bend as A
import ./Html.bend as H
import ./StyledHtml.bend as Styled

type Step is Data:
  Next{dest: U.Abs}
  Stop{message: String}

def error(e: P.Err) -> String:
  match e:
    case P.ErrDns{}:
      "Site não encontrado. Confira o endereço."
    case P.ErrTls{code,why}:
      "Não foi possível verificar a conexão segura."
    case P.ErrTimeout{}:
      "O site demorou para responder."
    case P.ErrUrl{}:
      "Endereço inválido."
    case _:
      "Não foi possível conectar ao site."

def redirect(from: U.Abs, to: Maybe<&2,U.Abs>) -> Step:
  match to:
    case None{}:
      Stop{"Redirecionamento inválido."}
    case Some{+dest}:
      downgrade = String.eq(U.abs.scheme_of(from),"https") && String.eq(U.abs.scheme_of(dest),"http")
      Bool.pick(Step,downgrade,Stop{"Redirecionamento para conexão insegura."},Next{dest})

def content(+url: U.Abs, +rows: String) -> Step:
  Bool.pick(Step,String.is_empty(rows),Stop{"Esta página não tem texto legível."},
    Stop{"OK\t" ++ A.show(url) ++ "\n" ++ rows})

def document(+url: U.Abs, res: P.Res, mime: String, large: Bool) -> Step:
  match mime large:
    case _ True{}:
      Stop{"Página grande demais para esta versão."}
    case "text/plain" False{}:
      content(url,"P\t" ++ H.clean(String.take(P.text(res),12000n)))
    case "text/html" False{}:
      content(url,Styled.read(url,P.text(res)))
    case "application/xhtml+xml" False{}:
      content(url,Styled.read(url,P.text(res)))
    case "" False{}:
      content(url,Styled.read(url,P.text(res)))
    case _ _:
      Stop{"Este formato ainda não é suportado."}

def read(url: U.Abs, res: P.Res, len: U32) -> Step:
  P.Res{+code,+hs,body} = res
  +mime = String.trim(U.abs.fst(U.take_to(String.to_lower(P.header(hs,"content-type")),59)))
  document(url,P.Res{code,hs,body},mime,(len > 524288 : U32))

def sized(url: U.Abs, code: U32, hs: Map<&2,List<&2,String>>, data: P.Body & U32) -> Step:
  (body,n) = data
  read(url,P.Res{code,hs,body},n)

def status(+url: U.Abs, res: P.Res, is_redirect: Bool, success: Bool) -> Step:
  P.Res{code,hs,body} = res
  match is_redirect success:
    case True{} _:
      redirect(url,A.resolve(url,P.header(hs,"location")))
    case False{} True{}:
      sized(url,code,hs,P.length(body))
    case _ _:
      Stop{"O site respondeu com HTTP " ++ U32.show(code) ++ "."}

def result(url: U.Abs, r: Result<&1,&1,P.Err,P.Res>) -> Step:
  match r:
    case Done{P.Res{+code,hs,body}}:
      status(url,P.Res{code,hs,body},P.redirect.code(code),((code >= 200) && (code < 300) : U32))
    case Fail{e}:
      Stop{error(e)}

def follow(left: Nat, step: Step) -> IO(Unit):
  match left step:
    case _ Stop{message}:
      IO.print(message)
    case 0n _:
      IO.print("Muitos redirecionamentos.")
    case 1n+n Next{+url}:
      headers = P.set(P.set(P.empty(),"accept","text/html, application/xhtml+xml, text/plain"),"user-agent","WebBrowser/0.2")
      do IO<Unit>:
        r : Result<&1,&1,P.Err,P.Res> <- Http.fetch.how("GET",A.show(url),headers,P.from_string(""),6500,P.ModeManual{})
        follow(n,result(url,r))

def start(url: Maybe<&2,U.Abs>) -> IO(Unit):
  match url:
    case Some{a}:
      follow(7n,Next{a})
    case None{}:
      IO.print("Digite um endereço HTTP ou HTTPS válido.")

def input(pair: File & Result<&1,&1,U32 & String,String>) -> IO(Unit):
  (f,r) = pair
  do IO<Unit>:
    File.close(f)
    raw : String <- IO.pass(String,r)
    start(A.address(raw))

def main() -> IO(Unit):
  do IO<Unit>:
    f : File <- IO.try(File,File.open("/dev/stdin","r"))
    pair : File & Result<&1,&1,U32 & String,String> <- File.read(f,8193)
    input(pair)
