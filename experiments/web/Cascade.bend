import Base
import ./Background.bend as Bg
import bend-kit-url@0.4.1.0/url.bend as U
import ./Values.bend as V
import ./Media.bend as M
import ./GridTemplate.bend as G
import ./Declarations.bend as D

type Node is Data:
  Node{tag: String, id: String, classes: List<&2,String>, link: Bool}

type Part is Data:
  Part{tag: String, id: String, classes: List<&2,String>, link: Bool}
  Root{}
  Child{}
  Bad{}

type Rule is Data:
  Rule{selector: List<&2,Part>, rank: U32, props: List<&2,D.Prop>, widths: List<&2,M.Range>}

def space(+c: Char) -> Char:
  Bool.pick(Char,Char.is_space(c),' ',c)

# Inline styles and class attributes have no block structure.
def scan(s: String, comment: Bool, rev: String) -> String:
  match s comment:
    case SNil{} _: String.reverse(rev)
    case SCon{'/',SCon{'*',t}} False{}: scan(t,True{},rev)
    case SCon{'*',SCon{'/',t}} True{}: scan(t,False{},rev)
    case SCon{c,t} True{}: scan(t,True{},rev)
    case SCon{c,t} False{}: scan(t,False{},SCon{space(c),rev})

# Unescaped CSS identifiers. Keep class and ID case intact, including
# non-ASCII characters. Numbers can occur after the initial character.
def letter(+c: Char) -> Bool:
  Chr{+v} = c
  Char.is_alpha(c) || U32.is_eq(v,95) || (v >= 128 : U32)

def name_tail(s: String) -> Bool:
  match s:
    case SNil{}: True{}
    case SCon{+c,t}: (letter(c) || Char.is_digit(c) || Char.is_eq(c,'-')) && name_tail(t)

def name(s: String) -> Bool:
  match s:
    case SCon{'-',SCon{+c,t}}: (letter(c) || Char.is_eq(c,'-')) && name_tail(t)
    case SCon{c,t}: letter(c) && name_tail(t)
    case _: False{}

def add(p: Part, kind: Char, +s: String) -> Part:
  match p kind:
    case Part{t,i,cs,l} 't':
      Bool.pick(Part,name(s) || String.eq(s,"*"),Part{String.to_lower(s),i,cs,l},Bad{})
    case Part{t,+i,cs,l} '#':
      Bool.pick(Part,String.is_empty(i) && name(s),Part{t,s,cs,l},Bad{})
    case Part{t,i,cs,l} '.':
      Bool.pick(Part,name(s),Part{t,i,s <> cs,l},Bad{})
    case Part{t,i,cs,False{}} ':':
      +key = String.to_lower(s)
      Bool.pick(Part,String.eq(key,"link") || String.eq(key,"any-link"),Part{t,i,cs,True{}},Bad{})
    case _ _: Bad{}

# A compound tests one element. Never salvage the prefix of an
# unsupported selector (in particular, an unknown state or :visited).
def read_part(s: String, kind: Char, rev: String, p: Part) -> Part:
  match s:
    case SNil{}: add(p,kind,String.reverse(rev))
    case SCon{'.',t}: read_part(t,'.',"",add(p,kind,String.reverse(rev)))
    case SCon{'#',t}: read_part(t,'#',"",add(p,kind,String.reverse(rev)))
    case SCon{':',t}: read_part(t,':',"",add(p,kind,String.reverse(rev)))
    case SCon{c,t}: read_part(t,kind,SCon{c,rev},p)

def simple(s: String) -> Part:
  match s:
    case SCon{'.',t}: read_part(t,'.',"",Part{"","",[],False{}})
    case SCon{'#',t}: read_part(t,'#',"",Part{"","",[],False{}})
    case SCon{':',+t}:
      Bool.pick(Part,String.eq(String.to_lower(t),"root"),Root{},read_part(t,':',"",Part{"","",[],False{}}))
    case other: read_part(other,'t',"",Part{"","",[],False{}})

# Rightmost compound first. A Child marker consumes no specificity
# and no element of the four-compound budget.
def parts(xs: List<&2,String>, acc: List<&2,Part>) -> List<&2,Part>:
  match xs:
    case Nil{}: acc
    case token <> tail: parts(tail,simple(token) <> acc)

def segment(xs: List<&2,String>, acc: List<&2,Part>) -> List<&2,Part>:
  match xs:
    case Nil{}: [Bad{}]
    case tokens: parts(tokens,acc)

def path(xs: List<&2,String>, acc: List<&2,Part>) -> List<&2,Part>:
  match xs:
    case Nil{}: [Bad{}]
    case s <> Nil{}: segment(D.words(s),acc)
    case s <> tail: path(tail,Child{} <> segment(D.words(s),acc))

# One ID outranks all classes possible in 128 characters. A class
# outweighs the maximum of four type selectors. Zero marks a bad path.
def score(xs: List<&2,Part>, +count: U32, +n: U32) -> U32:
  match xs count:
    case Nil{} _: n
    case Child{} <> tail _: score(tail,count,n)
    case _ 4: 0
    case Root{} <> rest _: score(rest,(count + 1 : U32),(n + 8 : U32))
    case Part{+tag,id,cs,link} <> rest _:
      a = Bool.pick(U32,String.is_empty(tag) || String.eq(tag,"*"),0,1)
      b = U32.from_nat(List.length(&2,String,cs))
      d = Bool.pick(U32,String.is_empty(id),0,1024)
      score(rest,(count + 1 : U32),(n + a + d + 8 * (b + Bool.to_u32(link)) : U32))
    case _ _: 0

def selector(ok: Bool, s: String, ps: List<&2,D.Prop>, +acc: List<&2,Rule>) -> List<&2,Rule>:
  match ok:
    case False{}: acc
    case True{}:
      +parts = path(String.split(s,'>'),[])
      +rank = score(parts,0,1)
      Bool.pick(List<&2,Rule>,U32.is_zero(rank),acc,Rule{parts,rank,ps,[M.all()]} <> acc)

def group(xs: List<&2,String>, +props: List<&2,D.Prop>, acc: List<&2,Rule>) -> List<&2,Rule>:
  match xs props:
    case _ Nil{}: acc
    case Nil{} _: acc
    case +s <> tail +ps:
      group(tail,ps,selector(Nat.is_le(String.length(s),128n),s,ps,acc))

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
      +text = names_after(String.split(names,';'))
      +selectors = List.take(&2,String,String.split(text,','),9n)
      limit = Bool.pick(Nat,String.eq(String.to_lower(String.trim(text)),":root"),96n,64n)
      fits = Nat.is_le(List.length(&2,String,selectors),8n)
      group(Bool.pick(List<&2,String>,fits,selectors,[]),D.limited(body,limit),acc)
    case _: acc

# Preserve each rule's original position. Unknown groups use the empty
# condition, so a nested style can never escape its enclosing block.
def restrict(xs: List<&2,Rule>, +ranges: List<&2,M.Range>) -> List<&2,Rule>:
  match xs ranges:
    case _ Nil{}: []
    case rs M.Range{0,4294967295} <> Nil{}: rs
    case Nil{} _: []
    case Rule{p,k,d,old} <> tail +rs:
      +w = M.cross(old,rs,[])
      +rest = restrict(tail,rs)
      Bool.pick(List<&2,Rule>,List.is_empty(&2,M.Range,w),rest,Rule{p,k,d,w} <> rest)

type Scope is Data:
  Scope{active: List<&2,M.Range>, stack: List<&2,List<&2,M.Range>>, out: List<&2,Rule>}

# Linked styles often put image replacement rules well after the reset.
# Beyond the full block budget, keep paint, visibility and flex direction rules together.
def paint_rule(late: Bool, +body: String) -> Bool:
  match late:
    case False{}: True{}
    case True{}:
      +low = String.to_lower(body)
      String.contains(low,"background") || String.contains(low,"display") || String.contains(low,"flex-direction")

def selected(ok: Bool, name: String, body: String, w: List<&2,M.Range>) -> List<&2,Rule>:
  match ok:
    case False{}: []
    case True{}: restrict(block([name,body],[]),w)

def enter(xs: List<&2,String>, s: Scope, late: Bool) -> Scope:
  match xs s:
    case name <> body <> Nil{} Scope{Nil{},stack,out}: Scope{[],stack,out}
    case name <> +body <> Nil{} Scope{+w,stack,out}:
      fresh = selected(paint_rule(late,body),name,body,w)
      Scope{w,stack,List.append(&2,Rule,fresh,out)}
    case name <> b <> c <> rest Scope{+w,stack,out}:
      group = String.to_lower(String.trim(names_after(String.split(name,';'))))
      next = M.cross(w,M.header(group),[])
      enter(b <> c <> rest,Scope{next,w <> stack,out},late)
    case _ Scope{w,prev <> stack,out}: Scope{prev,stack,out}
    case _ current: current

def result(s: Scope) -> List<&2,Rule>:
  Scope{w,stack,out} = s
  out

def close(rev: String, fields: List<&2,String>, s: Scope, late: Bool) -> Scope:
  enter(List.reverse(&2,String,String.reverse(rev) <> fields),s,late)

# Split the bounded source while stripping comments. Stop immediately at
# the last usable block instead of normalizing the rest of a large sheet.
def sheet(+extra: U32, s: String, comment: Bool, +left: U32, rev: String, fields: List<&2,String>, scope: Scope) -> List<&2,Rule>:
  match s comment left:
    case SNil{} _ _: result(close(rev,fields,scope,(left <= extra : U32)))
    case SCon{'/',SCon{'*',t}} False{} _: sheet(extra,t,True{},left,rev,fields,scope)
    case SCon{'*',SCon{'/',t}} True{} _: sheet(extra,t,False{},left,rev,fields,scope)
    case SCon{c,t} True{} _: sheet(extra,t,True{},left,rev,fields,scope)
    case SCon{'{',t} False{} _: sheet(extra,t,False{},left,"",String.reverse(rev) <> fields,scope)
    case SCon{'}',t} False{} 1: result(close(rev,fields,scope,(left <= extra : U32)))
    case SCon{'}',t} False{} +n: sheet(extra,t,False{},(n - 1 : U32),"",[],close(rev,fields,scope,(n <= extra : U32)))
    case SCon{c,t} False{} _: sheet(extra,t,False{},left,SCon{space(c),rev},fields,scope)

def active(xs: List<&2,Rule>, +w: U32) -> List<&2,Rule>:
  match xs:
    case Nil{}: []
    case Rule{p,r,d,+ranges} <> rest:
      +tail = active(rest,w)
      Bool.pick(List<&2,Rule>,M.matches(ranges,w),Rule{p,r,d,ranges} <> tail,tail)

def higher(a: Rule, b: Rule) -> Bool:
  Rule{p,x,d,w} = a
  Rule{q,y,e,z} = b
  (x >= y : U32)

def unsorted(s: String) -> List<&2,Rule>:
  List.take(&2,Rule,sheet(0,String.take(s,32768n),False{},128,"",[],Scope{[M.all()],[],[]}),192n)

def bind(xs: List<&2,D.Prop>, +base: U.Abs) -> List<&2,D.Prop>:
  match xs:
    case Nil{}: []
    case D.Backdrop{src,i} <> rest: D.Backdrop{Bg.absolute(base,src),i} <> bind(rest,base)
    case p <> rest: p <> bind(rest,base)

def paths(xs: List<&2,Rule>, +base: U.Abs) -> List<&2,Rule>:
  match xs:
    case Nil{}: []
    case Rule{p,k,props,w} <> tail: Rule{p,k,bind(props,base),w} <> paths(tail,base)

def linked(base: U.Abs, s: String) -> List<&2,Rule>:
  rs = sheet(192,String.take(s,32768n),False{},320,"",[],Scope{[M.all()],[],[]})
  paths(List.take(&2,Rule,rs,192n),base)

def parse(s: String) -> List<&2,Rule>:
  List.sort(~Rule,~higher,active(unsorted(s),800))

def has_classes(xs: List<&2,String>, +actual: List<&2,String>) -> Bool:
  match xs:
    case Nil{}: True{}
    case x <> rest: List.contains(~String,~String.eq,actual,x) && has_classes(rest,actual)

def fits(p: Part, n: Node) -> Bool:
  match p n:
    case Root{} Node{tag,id,classes,link}: String.eq(tag,"html")
    case Part{+t,+i,cs,l} Node{tag,id,actual,link}:
      (String.is_empty(t) || String.eq(t,"*") || String.eq(t,tag))
        && (String.is_empty(i) || String.eq(i,id))
        && (Bool.not(l) || link) && has_classes(cs,actual)
    case _ _: False{}

type Probe is Data:
  Miss{}
  Hit{left: List<&2,Part>, above: List<&2,Node>}

def checked(ok: Bool, result: Probe) -> Probe:
  match ok:
    case True{}: result
    case False{}: Miss{}

# Match a whole chain of direct children at once. In "a > b c", an
# inner b with the wrong parent must not hide a matching outer b.
def direct(ps: List<&2,Part>, ns: List<&2,Node>) -> Probe:
  match ps ns:
    case p <> Child{} <> rest n <> tail: checked(fits(p,n),direct(rest,tail))
    case p <> rest n <> tail: checked(fits(p,n),Hit{rest,tail})
    case _ _: Miss{}

# Anchor the first chain at the element. For each descendant gap, try
# the nearest complete chain first. Each step consumes at least one node.
def seek(fuel: List<&2,Node>, +ps: List<&2,Part>, ns: List<&2,Node>, fixed: Bool, found: Probe) -> Bool:
  match fuel ns fixed found:
    case _ _ _ Hit{Nil{},unused}: True{}
    case _ <> f _ _ Hit{+rest,+above}: seek(f,rest,above,False{},direct(rest,above))
    case _ <> f _ <> +tail False{} Miss{}: seek(f,ps,tail,False{},direct(ps,tail))
    case _ _ _ _: False{}

def matches(ps: List<&2,Part>, ns: List<&2,Node>) -> Bool:
  match ps ns:
    case p <> Nil{} n <> tail: fits(p,n)
    case +xs +ys: seek(ys,xs,ys,True{},direct(xs,ys))

def collect(xs: List<&2,Rule>, +path: List<&2,Node>) -> List<&2,D.Prop>:
  match xs:
    case Nil{}: []
    case Rule{ps,rank,props,w} <> tail:
      here = Bool.pick(List<&2,D.Prop>,matches(ps,path),props,[])
      List.append(&2,D.Prop,here,collect(tail,path))

# Rules are ordered by specificity, then newest first. The inline group
# comes first. An important declaration beats every normal declaration.
def winner(xs: List<&2,D.Prop>, +key: String, +best: U32, +priority: U32) -> U32:
  match xs priority:
    case _ 2: best
    case Nil{} _: best
    case D.Prop{k,v,False{}} <> tail 1: winner(tail,key,best,1)
    case D.Prop{k,v,i} <> tail +rank:
      +score = (1 + Bool.to_u32(i) : U32)
      +use = (score > rank : U32) && String.eq(k,key)
      winner(tail,key,Bool.pick(U32,use,v,best),Bool.pick(U32,use,score,rank))
    case _ <> tail r: winner(tail,key,best,r)

def get(xs: List<&2,D.Prop>, key: String, +fallback: U32) -> U32:
  +v = winner(xs,key,fallback,0)
  Bool.pick(U32,U32.is_eq(v,V.invalid()),fallback,v)

# Like winner, take the first normal rule unless an important rule wins.
def columns(xs: List<&2,D.Prop>, best: Maybe<&2,G.Template>) -> G.Template:
  match xs best:
    case Nil{} chosen: Maybe.default(&2,G.Template,chosen,G.single())
    case D.Columns{t,True{}} <> rest _: t
    case D.Columns{t,False{}} <> rest None{}: columns(rest,Some{t})
    case prop <> rest chosen: columns(rest,chosen)
