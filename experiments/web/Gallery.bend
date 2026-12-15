# One active page owns the cache and the channel. History holds only markup.
import Base
import ./Photo.bend as T
import ./Blit.bend as Blit

type Entry is Data:
  Entry{key: T.Asset, value: Maybe<&2,Blit.Bitmap>}

type Job is Data:
  Rest{}
  Scan{}
  Waiting{key: T.Asset, channel: Chan(Entry)}

type State is Data:
  State{entries: List<&2,Entry>, job: Job, revision: U32}

def wake(s: State, moved: Bool) -> State:
  match s moved:
    case State{xs,Rest{},v} True{}: State{xs,Scan{},v}
    case other _: other

def pending(s: State) -> Bool:
  match s:
    case State{xs,Rest{},v}: False{}
    case _: True{}

def flush(s: State) -> IO(Unit):
  match s:
    case State{xs,Waiting{k,ch},v}: Chan.close(Entry,ch)
    case _: IO.pure(Unit,Unit{})

def reset(s: State) -> State:
  State{xs,j,v} = s
  State{xs,Scan{},v}

def version(s: State) -> U32:
  State{xs,j,v} = s
  v

def lookup(xs: List<&2,Entry>, +key: T.Asset) -> Maybe<&2,Entry>:
  match xs:
    case Nil{}: None{}
    case Entry{+k,img} <> tail:
      Bool.pick(Maybe<&2,Entry>,T.same(k,key),Some{Entry{k,img}},lookup(tail,key))

# A failed decode also counts as a hit. Include partial intersections.
def visible(xs: List<&2,T.Slot>, +top: U32, +bottom: U32) -> List<&2,T.Slot>:
  match xs:
    case Nil{}: []
    case T.Slot{T.Asset{src,w,+h,bg},x,+y} <> tail:
      +rest = visible(tail,top,bottom)
      item : T.Slot = T.Slot{T.Asset{src,w,h,bg},x,y}
      Bool.pick(List<&2,T.Slot>,((y < bottom) && (y + h > top) : U32),item <> rest,rest)

def next(xs: List<&2,T.Slot>, +cache: List<&2,Entry>) -> Maybe<&2,T.Slot>:
  match xs:
    case Nil{}: None{}
    case T.Slot{+k,x,y} <> tail:
      Bool.pick(Maybe<&2,T.Slot>,Maybe.is_none(&2,Entry,lookup(cache,k)),Some{T.Slot{k,x,y}},next(tail,cache))

def uses(xs: List<&2,T.Slot>, +key: T.Asset) -> Bool:
  match xs:
    case Nil{}: False{}
    case T.Slot{k,x,y} <> tail: T.same(k,key) || uses(tail,key)

def keep(xs: List<&2,Entry>, +seen: List<&2,T.Slot>) -> List<&2,Entry>:
  match xs:
    case Nil{}: []
    case Entry{+k,v} <> tail:
      +rest = keep(tail,seen)
      Bool.pick(List<&2,Entry>,uses(seen,k),Entry{k,v} <> rest,rest)

def area(key: T.Asset) -> U32:
  T.Asset{url,w,h,bg} = key
  (w * h : U32)

def fits(xs: List<&2,Entry>, count: U32, pixels: U32) -> Bool:
  match xs:
    case Nil{}: ((count <= 12) && (pixels <= 262144) : U32)
    case Entry{k,None{}} <> tail: fits(tail,(count + 1 : U32),pixels)
    case Entry{k,Some{img}} <> tail: fits(tail,(count + 1 : U32),(pixels + area(k) : U32))

def prepare(+k: T.Asset, x: U32, y: U32, value: Maybe<&2,Image>) -> Entry:
  match value:
    case None{}: Entry{k,None{}}
    case Some{src}: Entry{k,Some{Blit.prepare(k,x,y,src)}}

def unpack(+k: T.Asset, x: U32, y: U32, r: Result<&1,&1,U32 & String,U32 & (String & String)>) -> Entry:
  match r:
    case Done{Tuple{0,Tuple{out,err}}}: prepare(k,x,y,T.done(T.read(T.side(k),out)))
    case _: Entry{k,None{}}

def fetch(+program: String, page: String, +k: T.Asset, x: U32, y: U32) -> IO(Entry):
  helper = String.take(program,Nat.sub(String.length(program),4n)) ++ "Imagens"
  do IO<Entry>:
    r : Result<&1,&1,U32 & String,U32 & (String & String)> <- Process.run(helper,[],T.request(page,k),900000,8000)
    return unpack(k,x,y,r)

def start(ok: Bool, +k: T.Asset, x: U32, y: U32, xs: List<&2,Entry>, v: U32, program: String, page: String) -> IO(State):
  match ok:
    case False{}: IO.pure(State,State{xs,Rest{},v})
    case True{}:
      do IO<State>:
        ch : Chan(Entry) <- IO.fork(Entry,fetch(program,page,k,x,y))
        return State{xs,Waiting{k,ch},v}

def admit(key: Maybe<&2,T.Slot>, +xs: List<&2,Entry>, v: U32, seen: List<&2,T.Slot>, program: String, page: String) -> IO(State):
  match key:
    case None{}: IO.pure(State,State{xs,Rest{},v})
    case Some{T.Slot{+k,x,y}}:
      +cache = Bool.pick(List<&2,Entry>,fits(xs,1,area(k)),xs,keep(xs,seen))
      start(fits(cache,1,area(k)),k,x,y,cache,v,program,page)

def insert(xs: List<&2,Entry>, v: U32, e: Entry) -> State:
  match e:
    case Entry{k,None{}}: State{Entry{k,None{}} <> xs,Scan{},v}
    case Entry{k,Some{img}}: State{Entry{k,Some{img}} <> xs,Scan{},(v + 1 : U32)}

def finish(xs: List<&2,Entry>, v: U32, k: T.Asset, ch: Chan(Entry), r: Poll<&1,&1,Maybe<&1,Entry>,Unit>) -> IO(State):
  match r:
    case Wait{u}: IO.pure(State,State{xs,Waiting{k,ch},v})
    case Ready{None{}}: IO.pure(State,insert(xs,v,Entry{k,None{}}))
    case Ready{Some{item}}:
      do IO<State>:
        Chan.close(Entry,ch)
        return insert(xs,v,item)

def tick(s: State, slots: List<&2,T.Slot>, +top: U32, height: U32, program: String, page: String) -> IO(State):
  match s:
    case State{+xs,Scan{},v}:
      +seen = visible(slots,top,(top + height : U32))
      admit(next(seen,xs),xs,v,seen,program,page)
    case State{xs,Waiting{k,+ch},v}:
      do IO<State>:
        r : Poll<&1,&1,Maybe<&1,Entry>,Unit> <- Chan.try_recv(Entry,ch,0)
        finish(xs,v,k,ch,r)
    case other: IO.pure(State,other)
