import Base
import ./GridTemplate.bend as G
import ./Declarations.bend as D

type Node is Data:
  Node{tag: String, id: String, classes: List<&2,String>, link: Bool}

type Part is Data:
  Part{tag: String, id: String, class_name: String, link: Bool}

type Rule is Data:
  Rule{selector: List<&2,Part>, rank: U32, props: List<&2,D.Prop>}

# Strip comments and normalize CSS whitespace. Skip unsupported nested
# blocks whole so @media rules cannot leak into the unconditional cascade.
def scan(s: String, comment: Bool, +level: U32, rev: String) -> String:
  match s comment:
    case SNil{} _: String.reverse(rev)
    case SCon{'/',SCon{'*',t}} False{}: scan(t,True{},level,rev)
    case SCon{'*',SCon{'/',t}} True{}: scan(t,False{},level,rev)
    case SCon{c,t} True{}: scan(t,True{},level,rev)
    case SCon{'{',t} False{}:
      scan(t,False{},(level + 1 : U32),SCon{'{',rev})
    case SCon{'}',t} False{}:
      scan(t,False{},(U32.max(1,level) - 1 : U32),SCon{Bool.pick(Char,(level > 1 : U32),' ','}' ),rev})
    case SCon{+c,t} False{}:
      scan(t,False{},level,SCon{Bool.pick(Char,Char.is_space(c),' ',c),rev})

def split(xs: List<&2,String>, id: Bool, link: Bool) -> Part:
  match xs id:
    case tag <> Nil{} _: Part{String.to_lower(tag),"","",link}
    case tag <> v <> Nil{} True{}: Part{String.to_lower(tag),v,"",link}
    case tag <> v <> Nil{} False{}: Part{String.to_lower(tag),"",v,link}
    case _ _: Part{"!","","",False{}}

def simple(+s: String, link: Bool) -> Part:
  +id = String.contains(s,"#")
  split(String.split(s,Bool.pick(Char,id,'#','.')),id,link)

# Match links without consulting history. Keep unknown pseudo-classes
# out of the rule budget, including :visited and compound state tests.
def pseudo(xs: List<&2,String>) -> Part:
  match xs:
    case name <> Nil{}: simple(name,False{})
    case name <> state <> Nil{}:
      +key = String.to_lower(state)
      Bool.pick(Part,String.eq(key,"link") || String.eq(key,"any-link"),simple(name,True{}),Part{"!","","",False{}})
    case _: Part{"!","","",False{}}

def valid_path(xs: List<&2,Part>) -> Bool:
  match xs:
    case Nil{}: True{}
    case Part{"!",i,c,l} <> tail: False{}
    case p <> tail: valid_path(tail)

def score(xs: List<&2,Part>, +n: U32) -> U32:
  match xs:
    case Nil{}: n
    case Part{+tag,id,c,link} <> rest:
      +a = Bool.pick(U32,String.is_empty(tag) || String.eq(tag,"*"),0,1)
      b = Bool.pick(U32,String.is_empty(c),0,16)
      d = Bool.pick(U32,String.is_empty(id),0,256)
      score(rest,(n + a + b + d + 16 * Bool.to_u32(link) : U32))

def parts(xs: List<&2,String>, acc: List<&2,Part>) -> List<&2,Part>:
  match xs:
    case Nil{}: acc
    case token <> tail: parts(tail,pseudo(String.split(token,':')) <> acc)

def group(xs: List<&2,String>, +props: List<&2,D.Prop>, +acc: List<&2,Rule>) -> List<&2,Rule>:
  match xs props:
    case _ Nil{}: acc
    case Nil{} _: acc
    case +selector <> tail +ps:
      +path = parts(D.words(String.take(selector,128n)),[])
      valid = Nat.is_le(String.length(selector),128n) && Nat.is_le(List.length(&2,Part,path),4n)
        && valid_path(path) && Bool.not(String.contains(selector,"@") || String.contains(selector,"[") || String.contains(selector,">"))
      group(tail,ps,Bool.pick(List<&2,Rule>,valid,Rule{path,score(path,0),ps} <> acc,acc))

# Drop statement at-rules before a selector without interpreting semicolons
# inside declarations or style attributes as rule boundaries.
def names_after(xs: List<&2,String>) -> String:
  match xs:
    case Nil{}: ""
    case s <> Nil{}: s
    case s <> rest: names_after(rest)

def block(xs: List<&2,String>, acc: List<&2,Rule>) -> List<&2,Rule>:
  match xs:
    case names <> body <> Nil{}:
      # Never apply just the first few selectors of an oversized reset.
      +selectors = List.take(&2,String,String.split(names_after(String.split(names,';')),','),9n)
      fits = Nat.is_le(List.length(&2,String,selectors),8n)
      group(Bool.pick(List<&2,String>,fits,selectors,[]),D.parse(body),acc)
    case _: acc

def rules(xs: List<&2,String>, acc: List<&2,Rule>) -> List<&2,Rule>:
  match xs:
    case Nil{}: acc
    case s <> rest: rules(rest,block(String.split(s,'{'),acc))

def higher(a: Rule, b: Rule) -> Bool:
  Rule{p,x,d} = a
  Rule{q,y,e} = b
  (x >= y : U32)

def unsorted(s: String) -> List<&2,Rule>:
  +text = scan(String.take(s,32768n),False{},0,"")
  blocks = List.take(&2,String,String.split(text,'}'),128n)
  List.take(&2,Rule,rules(blocks,[]),192n)

def parse(s: String) -> List<&2,Rule>:
  List.sort(~Rule,~higher,unsorted(s))

def fits(p: Part, n: Node) -> Bool:
  Part{+t,+i,+c,+needs_link} = p
  Node{tag,id,classes,link} = n
  +universal = String.eq(t,"*")
  (universal || String.eq(t,tag) || String.is_empty(t))
    && (String.is_empty(i) || String.eq(i,id))
    && (String.is_empty(c) || List.contains(~String,~String.eq,classes,c))
    && (Bool.not(needs_link) || link)
    && (needs_link || Bool.not(String.is_empty(t) && String.is_empty(i) && String.is_empty(c)))

def ancestors(xs: List<&2,Node>, +parts: List<&2,Part>) -> Bool:
  match xs parts:
    case _ Nil{}: True{}
    case Nil{} _: False{}
    case n <> tail +p <> +rest:
      ancestors(tail,Bool.pick(List<&2,Part>,fits(p,n),rest,p <> rest))

def matches(ps: List<&2,Part>, ns: List<&2,Node>) -> Bool:
  match ps ns:
    case p <> parts n <> tail: fits(p,n) && ancestors(tail,parts)
    case _ _: False{}

def collect(xs: List<&2,Rule>, +path: List<&2,Node>) -> List<&2,D.Prop>:
  match xs:
    case Nil{}: []
    case Rule{ps,rank,props} <> tail:
      here = Bool.pick(List<&2,D.Prop>,matches(ps,path),props,[])
      List.append(&2,D.Prop,here,collect(tail,path))

# Rules are ordered by specificity, then newest first. The inline group
# comes first. An important declaration beats every normal declaration.
def winner(xs: List<&2,D.Prop>, +key: String, +best: U32, +priority: U32) -> U32:
  match xs priority:
    case _ 2: best
    case Nil{} _: best
    case D.Columns{t,i} <> tail r: winner(tail,key,best,r)
    case D.Prop{k,v,i} <> tail +rank:
      +score = (1 + Bool.to_u32(i) : U32)
      +use = (score > rank : U32) && String.eq(k,key)
      winner(tail,key,Bool.pick(U32,use,v,best),Bool.pick(U32,use,score,rank))

def get(xs: List<&2,D.Prop>, key: String, fallback: U32) -> U32:
  winner(xs,key,fallback,0)

# Like winner, take the first normal rule unless an important rule wins.
def columns(xs: List<&2,D.Prop>, best: Maybe<&2,G.Template>) -> G.Template:
  match xs best:
    case Nil{} chosen: Maybe.default(&2,G.Template,chosen,G.single())
    case D.Columns{t,True{}} <> rest _: t
    case D.Columns{t,False{}} <> rest None{}: columns(rest,Some{t})
    case prop <> rest chosen: columns(rest,chosen)
