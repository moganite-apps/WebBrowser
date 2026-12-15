import Base
import bend-kit-url@0.4.1.0/url.bend as U
import ./Style.bend as S
import ./Address.bend as A
import ../navigation/Pages.bend as D
import ../reader/Article.bend as B

type Block is Data:
  Block{style: S.Style, item: D.Item}
  Picture{style: S.Style, src: String, width: U32, height: U32, target: String, alt: String}

type Document is Data:
  Reader{items: List<&2,D.Item>}
  Styled{body: S.Style, blocks: List<&2,Block>}

type Reply is Data:
  Loaded{url: String, items: Document}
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
      Loaded{url,Reader{List.reverse(&2,D.Item,x <> out)}}
    case s <> rest Some{x}:
      rows(rest,item(String.split(s,'\t')),url,x <> out)
    case _ _:
      Problem{"Não foi possível ler a página."}

def combine(style: Maybe<&2,S.Style>, entry: Maybe<&2,D.Item>) -> Maybe<&2,Block>:
  match style entry:
    case Some{s} Some{x}: Some{Block{s,x}}
    case _ _: None{}

def unpack(same: Bool, css: String, previous: S.Style) -> Maybe<&2,S.Style>:
  match same:
    case True{}: Some{previous}
    case False{}: S.read(css)

def style_of(b: Block) -> S.Style:
  match b:
    case Block{s,x}: s
    case Picture{s,url,w,h,to,alt}: s

def entry(style: Maybe<&2,S.Style>, fields: List<&2,String>) -> Maybe<&2,Block>:
  match style fields:
    case Some{s} "I" <> +url <> width <> height <> +to <> alt <> Nil{}:
      +w = Maybe.default(&2,U32,U32.read(width),65536)
      +h = Maybe.default(&2,U32,U32.read(height),65536)
      ok = safe(url) && (String.is_empty(to) || safe(to)) && ((w < 65536) && (h < 65536) : U32)
      Bool.pick(Maybe<&2,Block>,ok,Some{Picture{s,url,w,h,to,alt}},None{})
    case st rest: combine(st,item(rest))

def block(fields: List<&2,String>, old: String, previous: S.Style) -> String & Maybe<&2,Block>:
  match fields:
    case +css <> rest:
      (css,entry(unpack(String.eq(css,old),css,previous),rest))
    case _: ("",None{})

def styled(lines: List<&2,String>, next: String & Maybe<&2,Block>, url: String, body: S.Style, out: List<&2,Block>) -> Reply:
  match lines next:
    case Nil{} Tuple{key,Some{x}}: Loaded{url,Styled{body,List.reverse(&2,Block,x <> out)}}
    case s <> rest Tuple{key,Some{+b}}:
      styled(rest,block(String.split(s,'\t'),key,style_of(b)),url,body,b <> out)
    case _ _: Problem{"Estilo de página inválido."}

def sheet(s: Maybe<&2,S.Style>, lines: List<&2,String>, url: String) -> Reply:
  match s lines:
    case Some{+body} x <> rest:
      styled(rest,block(String.split(x,'\t'),S.show(body),body),url,body,[])
    case _ _: Problem{"Estilo de página incompleto."}

def document(fields: List<&2,String>, lines: List<&2,String>, url: String) -> Reply:
  match fields:
    case "CSS" <> css <> Nil{}: sheet(S.read(css),lines,url)
    case xs: rows(lines,item(xs),url,[])

def first(header: List<&2,String>, lines: List<&2,String>) -> Reply:
  match header lines:
    case "OK" <> +url <> Nil{} s <> rest:
      Bool.pick(Reply,safe(url),document(String.split(s,'\t'),rest,url),Problem{"Endereço inválido."})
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

# Only a preview can carry an opaque snapshot. Reader text strips ASCII
# controls, so the first record separator is always the protocol boundary.
# No snapshot enters the page cache or the address field.
type Initial is Data:
  Initial{reply: Reply, source: String}

def split(pair: String & String) -> Initial:
  (rows,raw) = pair
  Initial{decode(String.lines(rows)),raw}

def preview(r: Result<&1,&1,U32 & String,U32 & (String & String)>) -> Initial:
  match r:
    case Done{Tuple{0,Tuple{SCon{'+',out},err}}}: split(U.take_to(out,30))
    case other: Initial{answer(other),""}

def get(program: String, address: String) -> IO(Initial):
  do IO<Initial>:
    r : Result<&1,&1,U32 & String,U32 & (String & String)> <-
      Process.run(program,["preview"],address,655361,18000)
    return preview(r)

def styles(program: String, url: String, raw: String) -> IO(Reply):
  do IO<Reply>:
    r : Result<&1,&1,U32 & String,U32 & (String & String)> <-
      Process.run(program,["styles"],url ++ "\n" ++ raw,524288,6500)
    return answer(r)
