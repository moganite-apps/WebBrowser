# The default command emits only reader rows. The private preview command
# can also hand off a bounded HTML snapshot to a second, optional worker.
# bounded reader rows. No URL is passed as a shell command or local path.
import Base
import bend-kit-http@0.45.1.6/http.bend as Http
import bend-kit-http@0.45.1.6/pure.bend as P
import bend-kit-url@0.4.1.0/url.bend as U
import ./Address.bend as A
import ./Html.bend as H
import ./StyledHtml.bend as Styled
import ./FetchSheets.bend as Sheets

type Step is Data:
  Next{dest: U.Abs}
  Stop{message: String}
  Preview{message: String, source: String}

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

def snapshot(step: Step, pending: Bool, source: String) -> Step:
  match step pending:
    case Stop{msg} True{}: Preview{msg,source}
    case other _: other

def opening(+url: U.Abs, +raw: String, +page: Styled.Page, small: Bool, w: U32) -> Step:
  match small w:
    case True{} 0:
      +rows = Styled.render(page,[])
      pending = Bool.not(List.is_empty(&2,String,Styled.requests(page)) || String.is_empty(rows))
      snapshot(content(url,rows),pending,raw)
    case True{} width:
      +initial = Styled.preview(page,width)
      +rows = Styled.preview_rows(initial)
      pending = Styled.prepare_more(initial) || Bool.not(List.is_empty(&2,String,Styled.requests(page)))
      snapshot(content(url,rows),pending && Bool.not(String.is_empty(rows)),raw)
    case False{} _: content(url,Styled.render(page,[]))

def html(+url: U.Abs, +raw: String, small: Bool, width: U32) -> Step:
  opening(url,raw,Styled.parse(url,raw),small,width)

def document(+url: U.Abs, res: P.Res, mime: String, large: Bool, small: Bool, width: U32) -> Step:
  match mime large:
    case _ True{}:
      Stop{"Página grande demais para esta versão."}
    case "text/plain" False{}:
      content(url,"P\t" ++ H.clean(String.take(P.text(res),12000n)))
    case "text/html" False{}:
      html(url,P.text(res),small,width)
    case "application/xhtml+xml" False{}:
      html(url,P.text(res),small,width)
    case "" False{}:
      html(url,P.text(res),small,width)
    case _ _:
      Stop{"Este formato ainda não é suportado."}

def read(url: U.Abs, res: P.Res, +len: U32, w: U32) -> Step:
  P.Res{+code,+hs,body} = res
  +mime = String.trim(U.abs.fst(U.take_to(String.to_lower(P.header(hs,"content-type")),59)))
  document(url,P.Res{code,hs,body},mime,(len > 524288 : U32),(len <= 131072 : U32),w)

def sized(url: U.Abs, code: U32, hs: Map<&2,List<&2,String>>, data: P.Body & U32, w: U32) -> Step:
  (body,n) = data
  read(url,P.Res{code,hs,body},n,w)

def status(+url: U.Abs, res: P.Res, is_redirect: Bool, success: Bool, w: U32) -> Step:
  P.Res{code,hs,body} = res
  match is_redirect success:
    case True{} _:
      redirect(url,A.resolve(url,P.header(hs,"location")))
    case False{} True{}:
      sized(url,code,hs,P.length(body),w)
    case _ _:
      Stop{"O site respondeu com HTTP " ++ U32.show(code) ++ "."}

def result(url: U.Abs, r: Result<&1,&1,P.Err,P.Res>, w: U32) -> Step:
  match r:
    case Done{P.Res{+code,hs,body}}:
      status(url,P.Res{code,hs,body},P.redirect.code(code),((code >= 200) && (code < 300) : U32),w)
    case Fail{e}:
      Stop{error(e)}

def follow(left: Nat, step: Step, preview: Bool, +w: U32) -> IO(Unit):
  match left step:
    case _ Preview{message,source}:
      match preview:
        case True{}: IO.print("+" ++ message ++ SCon{Chr{30},source})
        case False{}: IO.print(message)
    case _ Stop{message}:
      IO.print(message)
    case 0n _:
      IO.print("Muitos redirecionamentos.")
    case 1n+n Next{+url}:
      headers = P.set(P.set(P.empty(),"accept","text/html, application/xhtml+xml, text/plain"),"user-agent","WebBrowser/0.3")
      do IO<Unit>:
        r : Result<&1,&1,P.Err,P.Res> <- Http.fetch.how("GET",A.show(url),headers,P.from_string(""),6500,P.ModeManual{})
        follow(n,result(url,r,w),preview,w)

def start(url: Maybe<&2,U.Abs>, preview: Bool, w: U32) -> IO(Unit):
  match url:
    case Some{a}:
      follow(7n,Next{a},preview,w)
    case None{}:
      IO.print("Digite um endereço HTTP ou HTTPS válido.")

def dispatch(args: List<String>, input: String) -> IO(Unit):
  match args:
    case _ <> "styles" <> Nil{}: Sheets.run(U.take_to(input,10))
    case _ <> "preview" <> w <> Nil{}: start(A.address(input),True{},Maybe.default(&2,U32,U32.read(w),800))
    case _ <> "preview" <> Nil{}: start(A.address(input),True{},0)
    case _: start(A.address(input),False{},0)

def input(args: List<String>, pair: File & Result<&1,&1,U32 & String,String>) -> IO(Unit):
  (f,r) = pair
  do IO<Unit>:
    File.close(f)
    raw : String <- IO.pass(String,r)
    dispatch(args,raw)

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    f : File <- IO.try(File,File.open("/dev/stdin","r"))
    pair : File & Result<&1,&1,U32 & String,String> <- File.read(f,133124)
    input(args,pair)
