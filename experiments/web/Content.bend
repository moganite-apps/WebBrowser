import Base
import ./Address.bend as A
import ../navigation/Pages.bend as D
import ../reader/Article.bend as B

type Reply is Data:
  Loaded{url: String, items: List<&2,D.Item>}
  Problem{reason: String}

def text(role: B.Role, s: String) -> D.Item:
  D.TextBlock{B.Block{role,s}}

def link(url: String, label: String) -> D.Item:
  D.Anchor{D.Web{url},label}

def home() -> List<&2,D.Item>:
  [text(B.Label{},"NOVA PÁGINA"),text(B.Title{},"Para onde vamos?"),
   text(B.Body{},"Digite um endereço na barra acima e pressione Enter. Para começar, experimente uma destas páginas."),
   link("https://www.iana.org/","IANA · Domínios da internet"),
   link("https://www.w3.org/MarkUp/Guide/","W3C · Guia de HTML"),
   link("https://news.ycombinator.com/","Hacker News · Tecnologia")]

def safe(+url: String) -> Bool:
  (String.starts_with(url,"https://") || String.starts_with(url,"http://"))
    && Nat.is_le(String.length(url),2048n) && A.clean(url)

def item(fields: List<&2,String>) -> Maybe<&2,D.Item>:
  match fields:
    case "A" <> +url <> label <> Nil{}:
      Bool.pick(Maybe<&2,D.Item>,safe(url),Some{link(url,label)},None{})
    case "T" <> s <> Nil{}:
      Some{text(B.Title{},s)}
    case "H" <> s <> Nil{}:
      Some{text(B.Heading{},s)}
    case "P" <> s <> Nil{}:
      Some{text(B.Body{},s)}
    case "Q" <> s <> Nil{}:
      Some{text(B.Quote{},s)}
    case _:
      None{}

def rows(lines: List<&2,String>, next: Maybe<&2,D.Item>, url: String, out: List<&2,D.Item>) -> Reply:
  match lines next:
    case Nil{} Some{x}:
      Loaded{url,List.reverse(&2,D.Item,x <> out)}
    case s <> rest Some{x}:
      rows(rest,item(String.split(s,'\t')),url,x <> out)
    case _ _:
      Problem{"Não foi possível ler a página."}

def first(header: List<&2,String>, lines: List<&2,String>) -> Reply:
  match header lines:
    case "OK" <> +url <> Nil{} s <> rest:
      Bool.pick(Reply,safe(url),rows(rest,item(String.split(s,'\t')),url,[]),Problem{"Endereço inválido."})
    case reason <> Nil{} Nil{}:
      Problem{String.take(reason,160n)}
    case _ _:
      Problem{"Resposta incompleta."}

def decode(lines: List<&2,String>) -> Reply:
  match lines:
    case h <> tail:
      first(String.split(h,'\t'),tail)
    case Nil{}:
      Problem{"O site não devolveu conteúdo."}

def answer(r: Result<&1,&1,U32 & String,U32 & (String & String)>) -> Reply:
  match r:
    case Done{Tuple{0,Tuple{out,err}}}:
      decode(String.lines(String.trim(out)))
    case Done{other}:
      Problem{"Não foi possível processar a página."}
    case Fail{e}:
      Problem{"A página demorou demais ou excedeu o limite de leitura."}

def get(program: String, address: String) -> IO(Reply):
  do IO<Reply>:
    r : Result<&1,&1,U32 & String,U32 & (String & String)> <-
      Process.run(program,[],address,524288,18000)
    return answer(r)
