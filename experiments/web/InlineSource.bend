# Keep one pending paragraph. Whitespace at element boundaries belongs
# to the next visible fragment, even if hidden elements intervene.
import Base
import ./Html.bend as H
import ./ImageSource.bend as Pic
import element-html@0.1.0.2/dom.bend as Dom

type Link is Data:
  Link{url: String, key: U32}

type Part is Data:
  Part{css: String, fields: List<&2,String>, key: U32, gap: Bool}
  Break{}

type Owner is Data:
  Owner{css: String, loose: Bool}

type Rows is Data:
  Rows{owner: Owner, rev: List<&2,Part>, gap: Bool, lines: List<&2,String>, count: U32, structures: U32}

def count(r: Rows) -> U32:
  Rows{owner,rev,gap,xs,n,groups} = r
  n

def owner(r: Rows) -> Owner:
  Rows{o,rev,g,xs,n,groups} = r
  o

# Only clean text, ASCII URLs and numbers reach this separator.
def packed(p: Part) -> String:
  match p:
    case Break{}: "B"
    case Part{s,fields,key,gap}:
      String.join(U32.show(key) <> U32.show(Bool.to_u32(gap)) <> s <> fields,SCon{Chr{31},""})

def pack(xs: List<&2,Part>) -> List<&2,String>:
  match xs:
    case Nil{}: []
    case v <> rest: packed(v) <> pack(rest)

def emit(plain: Bool, css: String, fields: List<&2,String>, owner: String, rev: List<&2,Part>) -> String:
  match plain:
    case True{}: String.join(css <> fields,"\t")
    case False{}: String.join(owner <> "J" <> pack(List.reverse(&2,Part,rev)),"\t")

def paragraph(o: Owner, xs: List<&2,Part>) -> String:
  match o xs:
    case Owner{+parent,loose} Part{+s,+fields,id,space} <> Nil{}:
      emit(loose || String.eq(s,parent),s,fields,parent,[Part{s,fields,id,space}])
    case Owner{parent,loose} rev: emit(False{},"",[],parent,rev)

def flush(r: Rows, next: Owner) -> Rows:
  match r:
    case Rows{o,Nil{},g,xs,n,groups}: Rows{next,[],False{},xs,n,groups}
    case Rows{o,rev,g,xs,n,groups}: Rows{next,[],False{},paragraph(o,rev) <> xs,n,groups}

# Keep table structure bounded without charging every row and empty
# cell against the text and link budget. The decoder accepts 1,024 records.
def full(r: Rows) -> Bool:
  Rows{o,rev,g,xs,n,groups} = r
  ((n >= 240) || (groups >= 240) : U32)

def structural(opt: String) -> Bool:
  match opt:
    case SCon{'T',s}: True{}
    case SCon{'R',s}: True{}
    case SCon{'C',s}: True{}
    case _: False{}

def start(r: Rows, css: String, +opt: String) -> Rows:
  Rows{o,rev,g,xs,n,groups} = r
  +extra = Bool.to_u32(structural(opt))
  Rows{o,rev,g,(css ++ "\tF\t" ++ opt) <> xs,(n + 1 - extra : U32),(groups + extra : U32)}

def end(r: Rows) -> Rows:
  Rows{o,rev,g,xs,n,groups} = r
  Rows{o,rev,g,"E" <> xs,n,groups}

def results(r: Rows) -> H.Rows:
  Rows{o,rev,g,xs,n,groups} = r
  H.Rows{"",[],xs,n}

def finish(+r: Rows) -> String:
  H.finish(results(flush(r,owner(r))))

def label(url: String, text: String) -> List<&2,String>:
  match url:
    case SNil{}: ["P",text]
    case u: ["A",u,text]

def word(empty: Bool, r: Rows, css: String, link: Link, value: String, first: Bool, last: Bool) -> Rows:
  match empty r link:
    case True{} Rows{o,rev,g,xs,n,groups} _: Rows{o,rev,g || first,xs,n,groups}
    case False{} Rows{o,rev,g,xs,n,groups} Link{url,id}: Rows{o,Part{css,label(url,value),id,g || first} <> rev,last,xs,(n + 1 : U32),groups}

# Collapse ordinary whitespace once. Keep non-breaking spaces in words.
def clean(raw: String, r: Rows, css: String, link: Link, +first: Bool, +gap: Bool, +rev: String) -> Rows:
  match raw:
    case SNil{}: word(String.is_empty(rev),r,css,link,String.reverse(rev),first,gap)
    case SCon{Chr{+c},rest}:
      +blank = ((c <= 32) || ((c >= 127) && (c < 160)) || ((c >= 8232) && (c <= 8238)) : U32)
      +empty = String.is_empty(rev)
      before = Bool.pick(String,gap && Bool.not(empty),SCon{' ',rev},rev)
      clean(rest,r,css,link,first || (blank && empty),blank,Bool.pick(String,blank,rev,SCon{Chr{c},before}))

def text(r: Rows, css: String, link: Link, raw: String) -> Rows:
  clean(String.take(raw,4096n),r,css,link,False{},False{},"")

def line(r: Rows) -> Rows:
  Rows{o,rev,g,xs,n,groups} = r
  Rows{o,Break{} <> rev,False{},xs,(n + 1 : U32),groups}

def picture(src: String, r: Rows, css: String, link: Link, +attrs: List<&2,Dom.Attr>) -> Rows:
  match src:
    case SNil{}: text(r,css,link,H.attr(attrs,"alt"))
    case url:
      Rows{o,rev,g,xs,n,groups} = r
      Link{to,id} = link
      +alt = String.take(H.clean(H.attr(attrs,"alt")),160n)
      title = Bool.pick(String,String.is_empty(alt),"Imagem",alt)
      w = U32.show(Pic.dimension(H.attr(attrs,"width")))
      h = U32.show(Pic.dimension(H.attr(attrs,"height")))
      fields : List<&2,String> = ["I",url,w,h,to,title]
      Rows{o,Part{css,fields,id,g} <> rev,False{},xs,(n + 1 : U32),groups}
