import Base
import ./Background.bend as Bg
import ./StylePool.bend as P
import bend-kit-url@0.4.1.0/url.bend as U
import ./Style.bend as S
import ./FlexStyle.bend as X
import ./Address.bend as A
import ../navigation/Pages.bend as D
import ../reader/Article.bend as B

type Span is Data:
  Run{style: S.Style, space: Bool, anchor: U32, to: String, text: String, src: String, width: U32, height: U32}
  Break{}

type Block is Data:
  Paragraph{style: S.Style, spans: List<&2,Span>}
  Block{style: S.Style, item: D.Item}
  Group{style: S.Style, options: X.Options, children: +List<Block>}
  Picture{style: S.Style, src: String, width: U32, height: U32, target: String, alt: String}

type Variant is Data:
  Variant{minimum: U32, body: S.Style, blocks: List<&2,Block>}

type Document is Data:
  Adaptive{largest: Variant, smaller: List<&2,Variant>}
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
    case Paragraph{s,runs}: s
    case Block{s,x}: s
    case Picture{s,url,w,h,to,alt}: s
    case Group{s,o,children}: s

def entry(style: Maybe<&2,S.Style>, fields: List<&2,String>) -> Maybe<&2,Block>:
  match style fields:
    case Some{s} "K" <> +url <> +to <> width <> height <> Nil{}:
      +w = S.number(width)
      +h = S.number(height)
      ok = safe(url) && (String.is_empty(to) || safe(to)) && ((w > 0) && (h > 0) && (w <= 10000) && (h <= 10000) : U32)
      Bool.pick(Maybe<&2,Block>,ok,Some{Picture{s,url,w,h,to,""}},None{})
    case Some{s} "I" <> +url <> width <> height <> +to <> alt <> Nil{}:
      +w = Maybe.default(&2,U32,U32.read(width),65536)
      +h = Maybe.default(&2,U32,U32.read(height),65536)
      ok = safe(url) && (String.is_empty(to) || safe(to)) && ((w < 65536) && (h < 65536) : U32)
      Bool.pick(Maybe<&2,Block>,ok,Some{Picture{s,url,w,h,to,alt}},None{})
    case st rest: combine(st,item(rest))

# A box begins with an F record. Its matching E restores the parent.
# Keep the old leaf records and their consecutive-style cache unchanged.
type Token is Data:
  Start{style: S.Style, options: X.Options}
  Leaf{key: String, block: Block}
  End{}
  Invalid{}
  Finished{}

type Level is Data:
  Level{style: S.Style, options: X.Options, previous: List<&2,Block>}

type More is Data:
  Raw{lines: List<&2,String>}
  Cached{tokens: List<&2,Token>}

type Stream is Data:
  Stream{head: Token, rest: More}

def start(style: Maybe<&2,S.Style>, options: Maybe<&2,X.Options>) -> Token:
  match style options:
    case Some{s} Some{o}: Start{s,o}
    case _ _: Invalid{}

def leaf(key: String, b: Maybe<&2,Block>) -> Token:
  match b:
    case Some{x}: Leaf{key,x}
    case _: Invalid{}

# Reuse the address and image checks of ordinary leaf records. The local
# anchor number distinguishes adjacent links, even with the same URL.
def span(key: U32, gap: Bool, b: Maybe<&2,Block>) -> Maybe<&2,Span>:
  match b:
    case Some{Block{s,D.TextBlock{B.Block{r,t}}}}: Some{Run{s,gap,0,"",t,"",0,0}}
    case Some{Block{s,D.Anchor{D.Web{u},t}}}: Some{Run{s,gap,key,u,t,"",0,0}}
    case Some{Picture{s,src,w,h,u,alt}}: Some{Run{s,gap,key,u,alt,src,w,h}}
    case _: None{}

def fragment(fields: List<&2,String>, styles: List<&2,S.Style>) -> Maybe<&2,Span>:
  match fields:
    case "B" <> Nil{}: Some{Break{}}
    case k <> gap <> css <> parts:
      +id = S.number(k)
      +space = S.number(gap)
      item = span(id,U32.is_eq(space,1),entry(P.read(styles,css),parts))
      Bool.pick(Maybe<&2,Span>,((id <= 250) && (space <= 1) : U32),item,None{})
    case _: None{}

def paragraph(fuel: Nat, s: S.Style, xs: List<&2,String>, part: Maybe<&2,Span>, out: List<&2,Span>, +styles: List<&2,S.Style>) -> Maybe<&2,Block>:
  match fuel xs part:
    case 1n+n x <> rest Some{r}:
      paragraph(n,s,rest,fragment(String.split(x,Chr{31}),styles),r <> out,styles)
    case _ Nil{} Some{r}: Some{Paragraph{s,List.reverse(&2,Span,r <> out)}}
    case _ _ _: None{}

def rich(css: String, parts: List<&2,String>, style: Maybe<&2,S.Style>, +styles: List<&2,S.Style>) -> Token:
  match parts style:
    case x <> rest Some{s}: leaf(css,paragraph(240n,s,rest,fragment(String.split(x,Chr{31}),styles),[],styles))
    case _ _: Invalid{}

def background(opts: String, +url: String, +x: U32, +y: U32, +w: U32, +h: U32) -> Maybe<&2,X.Options>:
  ok = safe(url) && Bg.valid_axis(x) && Bg.valid_axis(y) && (Bg.fitted(w,h) || (Bg.valid_size(w) && Bg.valid_size(h)))
  Bool.pick(Maybe<&2,X.Options>,ok,X.with_image(X.parse(opts),Bg.Layer{url,x,y,w,h}),None{})

def record(kind: String, css: String, rest: List<&2,String>, style: Maybe<&2,S.Style>, styles: List<&2,S.Style>) -> Token:
  match kind rest:
    case "F" opts <> Nil{}: start(style,X.parse(opts))
    case "F" opt <> url <> x <> y <> w <> h <> Nil{}:
      start(style,background(opt,url,S.number(x),S.number(y),S.number(w),S.number(h)))
    case "J" parts: rich(css,parts,style,styles)
    case k xs: leaf(css,entry(style,k <> xs))

def token(fields: List<&2,String>, old: String, previous: S.Style) -> Token:
  match fields:
    case +css <> kind <> rest: record(kind,css,rest,unpack(String.eq(css,old),css,previous),[])
    case "E" <> Nil{}: End{}
    case _: Invalid{}

def stream(lines: More, old: String, previous: S.Style) -> Stream:
  match lines:
    case Raw{s <> rest}: Stream{token(String.split(s,'\t'),old,previous),Raw{rest}}
    case Cached{t <> rest}: Stream{t,Cached{rest}}
    case _: Stream{Finished{},Raw{[]}}

def group(s: S.Style, opt: X.Options, rev: List<&2,Block>) -> Block:
  Group{s,opt,List.reverse(&2,Block,rev)}

def styled(fuel: Nat, input: Stream, stack: List<&2,Level>, url: String, body: S.Style, out: List<&2,Block>) -> Reply:
  match fuel input stack:
    case _ Stream{Finished{},xs} Nil{}:
      Loaded{url,Styled{body,List.reverse(&2,Block,out)}}
    case 1n+n Stream{Leaf{key,+b},xs} levels:
      styled(n,stream(xs,key,style_of(b)),levels,url,body,b <> out)
    case 1n+n Stream{Start{s,o},xs} levels:
      styled(n,stream(xs,"",S.initial()),Level{s,o,out} <> levels,url,body,[])
    case 1n+n Stream{End{},xs} Level{s,o,saved} <> levels:
      styled(n,stream(xs,"",S.initial()),levels,url,body,group(s,o,out) <> saved)
    case 1n+n Stream{Finished{},xs} Level{s,o,saved} <> levels:
      # The reader's 240-block limit may stop inside a container.
      styled(n,Stream{Finished{},Raw{[]}},levels,url,body,group(s,o,out) <> saved)
    case _ _ _: Problem{"Estilo de página inválido."}

def sheet(s: Maybe<&2,S.Style>, lines: List<&2,String>, url: String) -> Reply:
  match s lines:
    case Some{+body} x <> rest:
      styled(1024n,stream(Raw{x <> rest},S.show(body),body),[],url,body,[])
    case _ _: Problem{"Estilo de página incompleto."}

# Each reference reads one previously validated token from the first
# profile, at the same position or one row on either side. A reference
# beyond the source is invalid. No offsets or recursive expansion.
type Slice is Data:
  Slice{lines: List<&2,String>, rest: List<&2,String>}

def cut(xs: List<&2,String>, rev: List<&2,String>) -> Slice:
  match xs:
    case Nil{}: Slice{List.reverse(&2,String,rev),[]}
    case SCon{'W',SCon{'\t',t}} <> rest:
      Slice{List.reverse(&2,String,rev),SCon{'W',SCon{'\t',t}} <> rest}
    case SCon{'R',SCon{'\t',t}} <> rest:
      Slice{List.reverse(&2,String,rev),SCon{'R',SCon{'\t',t}} <> rest}
    case x <> rest: cut(rest,x <> rev)

def literal(fields: List<&2,String>, +styles: List<&2,S.Style>) -> Token:
  match fields:
    case +css <> kind <> rest: record(kind,css,rest,P.read(styles,css),styles)
    case "E" <> Nil{}: End{}
    case _: Invalid{}

def reuse(s: String, prior: List<&2,Token>, left: Token, styles: List<&2,S.Style>) -> Token:
  match s prior:
    case "=" t <> rest: t
    case "<" _: left
    case ">" x <> t <> rest: t
    case row _: literal(String.split(row,'\t'),styles)

def tokens(xs: List<&2,String>, prior: List<&2,Token>, left: Token, +styles: List<&2,S.Style>) -> List<&2,Token>:
  match xs prior:
    case Nil{} _: []
    case s <> rest +old <> +tail:
      reuse(s,old <> tail,left,styles) <> tokens(rest,tail,old,styles)
    case s <> rest Nil{}:
      reuse(s,[],left,styles) <> tokens(rest,[],Invalid{},styles)

type Versions is Data:
  Versions{base: List<&2,Token>, last: U32, variants: List<&2,Variant>}
  Broken{}

def push(r: Reply, ts: List<&2,Token>, +w: U32, previous: Versions) -> Versions:
  match r previous:
    case Loaded{url,Styled{body,blocks}} Versions{old,last,Nil{}}:
      Versions{ts,w,[Variant{w,body,blocks}]}
    case Loaded{url,Styled{body,blocks}} Versions{base,last,variants}:
      Versions{base,w,Variant{w,body,blocks} <> variants}
    case _ _: Broken{}

def valid_width(xs: List<&2,Variant>, last: U32, +w: U32) -> Bool:
  match xs:
    case Nil{}: U32.is_zero(w)
    case _: (w > last : U32) && (w < 4294967295 : U32)

def variant(ok: Bool, +ts: List<&2,Token>, style: Maybe<&2,S.Style>, w: U32, prev: Versions) -> Versions:
  match ok style:
    case True{} Some{body}:
      result = styled(1024n,stream(Cached{ts},"",S.initial()),[],"",body,[])
      push(result,ts,w,prev)
    case _ _: Broken{}

def choose(rest: List<&2,Variant>, v: Variant, +w: U32) -> Variant:
  match rest v:
    case Nil{} item: item
    case next <> tail Variant{+lo,s,xs}:
      Bool.pick(Variant,(w >= lo : U32),Variant{lo,s,xs},choose(tail,next,w))

# Returning to the initial rule set shares the entire decoded tree.
def restore(ok: Bool, +w: U32, v: Variant, previous: Versions) -> Versions:
  match ok v previous:
    case True{} Variant{lo,s,blocks} Versions{base,last,vs}:
      Versions{base,w,Variant{w,s,blocks} <> vs}
    case _ _ _: Broken{}

def decode_width(fields: List<&2,String>, xs: List<&2,String>, previous: Versions, styles: List<&2,S.Style>) -> Versions:
  match fields xs previous:
    case "R" <> key <> Nil{} Nil{} Versions{base,+last,+v <> +vs}:
      +w = S.number(key)
      restore(valid_width(v <> vs,last,w),w,choose(vs,v,0),Versions{base,last,v <> vs})
    case "W" <> key <> css <> Nil{} rows Versions{+base,+last,+variants}:
      +w = S.number(key)
      ts = tokens(rows,base,Invalid{},styles)
      variant(valid_width(variants,last,w),ts,S.read(css),w,Versions{base,last,variants})
    case _ _ _: Broken{}

def lines_of(s: Slice) -> List<&2,String>:
  Slice{xs,rest} = s
  xs

def more_of(s: Slice) -> List<&2,String>:
  Slice{xs,rest} = s
  rest

def widths(fuel: Nat, lines: List<&2,String>, acc: Versions, url: String, +styles: List<&2,S.Style>) -> Reply:
  match fuel lines acc:
    # If every width collapsed, retain the ordinary single document.
    case _ Nil{} Versions{base,last,Variant{lo,s,blocks} <> Nil{}}: Loaded{url,Styled{s,blocks}}
    case _ Nil{} Versions{base,last,v <> rest}: Loaded{url,Adaptive{v,rest}}
    case 1n+n heading <> tail Versions{base,last,vs}:
      +part = cut(tail,[])
      next = decode_width(String.split(heading,'\t'),lines_of(part),Versions{base,last,vs},styles)
      widths(n,more_of(part),next,url,styles)
    case _ _ _: Problem{"Estilos responsivos inválidos."}

def dictionary(fuel: Nat, xs: List<&2,String>, styles: List<&2,S.Style>, url: String, valid: Bool) -> Reply:
  match fuel xs valid:
    case _ _ False{}: Problem{"Estilo compartilhado inválido."}
    case 1n+n SCon{'D',SCon{'\t',css}} <> tail True{}:
      +entry = S.read(css)
      value = Maybe.default(&2,S.Style,entry,S.initial())
      dictionary(n,tail,value <> styles,url,Maybe.is_some(&2,S.Style,entry))
    case _ rows True{}: widths(6n,rows,Versions{[],0,[]},url,List.reverse(&2,S.Style,styles))

def document(fields: List<&2,String>, lines: List<&2,String>, url: String) -> Reply:
  match fields:
    case "MQ" <> Nil{}: dictionary(U32.to_nat(P.capacity()),lines,[],url,True{})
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

def get(program: String, address: String, width: U32) -> IO(Initial):
  do IO<Initial>:
    r : Result<&1,&1,U32 & String,U32 & (String & String)> <-
      Process.run(program,["preview",U32.show(width)],address,655361,18000)
    return preview(r)

def styles(program: String, url: String, raw: String) -> IO(Reply):
  do IO<Reply>:
    r : Result<&1,&1,U32 & String,U32 & (String & String)> <-
      Process.run(program,["styles"],url ++ "\n" ++ raw,524288,6500)
    return answer(r)
