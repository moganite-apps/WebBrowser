# Intersect one thread at a time with the same frame boundaries. The input
# contains four unsigned integers per line, sorted by thread and start.
# Only the current chunk and the per-movement totals need to stay live.
import Base

type Codes is Data:
  Codes{cpu: U32, ready: U32, preempt: U32, blocked: U32, irq: U32}

type Cost is Data:
  Cost{cpu: U32, ready: U32, preempt: U32, blocked: U32, irq: U32, longest: U32}

def zero() -> Cost:
  Cost{0,0,0,0,0,0}

def charge(c: Cost, codes: Codes, +state: U32, +us: U32) -> Cost:
  Cost{run,r,p,w,i,peak} = c
  Codes{a,b,d,e,f} = codes
  +rq = U32.is_eq(state,b)
  +pre = U32.is_eq(state,d)
  Cost{(run + Bool.pick(U32,U32.is_eq(state,a),us,0) : U32),
    (r + Bool.pick(U32,rq,us,0) : U32),(p + Bool.pick(U32,pre,us,0) : U32),
    (w + Bool.pick(U32,U32.is_eq(state,e),us,0) : U32),
    (i + Bool.pick(U32,U32.is_eq(state,f),us,0) : U32),
    U32.max(peak,Bool.pick(U32,rq || pre,us,0))}

type Entry is Data:
  Entry{thread: U32, index: U32, width: U32, cost: Cost}

type Log is Data:
  Log{thread: U32, index: U32, stops: List<&2,U32>, from: U32, cost: Cost, done: List<&2,Entry>}

# Stop times include every movement, even when two clock reads agree.
def advance(more: Bool, +id: U32, j: U32, +end: U32, rest: List<&2,U32>, left: U32, c: Cost,
  done: List<&2,Entry>) -> Log:
  match more:
    case False{}: Log{id,j,end <> rest,left,c,done}
    case True{}:
      +k = (j + 1 : U32)
      Log{id,k,rest,end,zero(),Entry{id,k,(end - left : U32),c} <> done}

def walk(fuel: List<&2,U32>, active: Bool, log: Log, +codes: Codes, +a: U32, +b: U32, +state: U32) -> Log:
  match fuel active log:
    case _ <> tail True{} Log{+id,+j,+end <> rest,+left,c,done}:
      +lo = U32.max(a,left)
      +hi = U32.min(b,end)
      next = charge(c,codes,state,(U32.max(lo,hi) - lo : U32))
      +more = (b >= end : U32)
      walk(tail,more,advance(more,id,j,end,rest,left,next,done),codes,a,b,state)
    case _ _ other: other

def span(+log: Log, codes: Codes, a: U32, b: U32, state: U32) -> Log:
  Log{id,j,rest,t,c,done} = log
  walk(rest,True{},log,codes,a,b,state)

type Plan is Data:
  Plan{first: U32, stops: List<&2,U32>, codes: Codes}

def entries(log: Log) -> List<&2,Entry>:
  Log{id,j,rest,t,c,done} = log
  done

def switch_thread(same: Bool, log: Log, plan: Plan, id: U32) -> Log:
  match same log plan:
    case True{} x _: x
    case False{} x Plan{first,stops,codes}:
      Log{id,0,stops,first,zero(),entries(span(x,codes,0,4294967295,0))}

def event(+log: Log, +plan: Plan, +id: U32, +at: U32, sub: U32, state: U32, us: U32, ns: U32) -> Log:
  Log{prev,j,rest,left,c,done} = log
  Plan{first,ends,codes} = plan
  end = (at + us + (sub + ns) / 1000 : U32)
  span(switch_thread(U32.is_eq(prev,id),log,plan,id),codes,at,end,state)

# Preserve the sub-microsecond remainder when forming the end. Absolute
# nanoseconds since the recording started can exceed a 32-bit word.
type Field is Data:
  Thread{}
  Start{id: U32}
  State{id: U32, at: U32, sub: U32}
  Duration{id: U32, at: U32, sub: U32, state: U32}

type Cursor is Data:
  Cursor{log: Log, field: Field, whole: U32, frac: U32}
  Invalid{}

def column(sep: U32, field: Field, +hi: U32, +lo: U32, log: Log, plan: Plan) -> Cursor:
  match sep field:
    case 32 Thread{}: Cursor{log,Start{(hi * 1000 + lo : U32)},0,0}
    case 32 Start{id}: Cursor{log,State{id,hi,lo},0,0}
    case 32 State{id,t,s}: Cursor{log,Duration{id,t,s,(hi * 1000 + lo : U32)},0,0}
    case 10 Duration{id,t,s,code}: Cursor{event(log,plan,id,t,s,code,hi,lo),Thread{},0,0}
    case _ _: Invalid{}

def digit(ok: Bool, +x: U32, field: Field, hi: U32, lo: U32, log: Log, plan: Plan) -> Cursor:
  match ok:
    case True{}:
      +v = (lo * 10 + x - 48 : U32)
      Cursor{log,field,(hi * 10 + v / 1000 : U32),(v % 1000 : U32)}
    case False{}: column(x,field,hi,lo,log,plan)

def scan(xs: String, cursor: Cursor, +plan: Plan) -> Cursor:
  match xs cursor:
    case SCon{Chr{+x},tail} Cursor{log,f,h,l}:
      scan(tail,digit(((x >= 48) && (x <= 57) : U32),x,f,h,l,log,plan),plan)
    case _ c: c

def gap(x: U32) -> String:
  " " ++ U32.show(x)

# Each thread must account for the full width of every step. Never
# silently count a hole in an export as time waiting for the CPU.
def complete(xs: List<&2,Entry>) -> Bool:
  match xs:
    case Nil{}: True{}
    case Entry{id,i,width,Cost{a,b,c,d,e,m}} <> rest:
      U32.is_eq(width,(a + b + c + d + e : U32)) && complete(rest)

def emit(xs: List<&2,Entry>) -> IO(Unit):
  match xs:
    case Nil{}: IO.pure(Unit,Unit{})
    case Entry{id,i,width,Cost{cpu,r,p,w,q,m}} <> rest:
      do IO<Unit>:
        IO.print(U32.show(id) ++ gap(i) ++ gap(cpu) ++ gap(r) ++ gap(p) ++ gap(w) ++ gap(q) ++ gap(m))
        emit(rest)

def checked(ok: Bool, rows: List<&2,Entry>) -> IO(Unit):
  match ok rows:
    case True{} x <> tail: emit(List.reverse(&2,Entry,x <> tail))
    case _ _: IO.die(Unit,1,"incomplete thread coverage")

def finish(cursor: Cursor, plan: Plan) -> IO(Unit):
  match cursor plan:
    case Cursor{log,Thread{},0,0} Plan{a,b,codes}:
      +rows = entries(span(log,codes,0,4294967295,0))
      checked(complete(rows),rows)
    case _ _: IO.die(Unit,1,"invalid or truncated event stream")

type Input is Type:
  Input{file: File, text: String}
  Failed{code: U32, msg: String}

def unpack(pair: File & Result<&1,&1,U32 & String,String>) -> IO(Input):
  match pair:
    case Tuple{file,Done{text}}: IO.pure(Input,Input{file,text})
    case Tuple{file,Fail{Tuple{n,msg}}}:
      do IO<Input>:
        File.close(file)
        return Failed{n,msg}

def stream(fuel: Nat, input: Input, cursor: Cursor, +plan: Plan) -> IO(Unit):
  match fuel input:
    case _ Failed{n,msg}: IO.die(Unit,n,msg)
    case _ Input{file,SNil{}}:
      do IO<Unit>:
        File.close(file)
        finish(cursor,plan)
    case 0n Input{file,text}:
      do IO<Unit>:
        File.close(file)
        IO.die(Unit,1,"event stream too large")
    case 1n+k Input{file,text}:
      do IO<Unit>:
        updated : Cursor <- IO.pure(Cursor,scan(text,cursor,plan))
        pair : File & Result<&1,&1,U32 & String,String> <- File.read(file,65536)
        next : Input <- unpack(pair)
        stream(k,next,updated,plan)

def close(pair: File & Result<&1,&1,U32 & String,String>) -> IO(String):
  (handle,result) = pair
  do IO<String>:
    File.close(handle)
    IO.pass(String,result)

def number(x: String) -> U32:
  Maybe.default(&2,U32,U32.read(x),4294967295)

# ReleaseProbe prints the same eight phase durations as IconTrace. In
# schedule mode a single step already includes all the work.
def elapsed(fields: List<&2,String>) -> U32:
  match fields:
    case "step" <> x <> Nil{}: number(x)
    case "phase" <> y <> "0" <> "1" <> a <> b <> c <> d <> e <> f <> g <> h <> Nil{}:
      (number(a) + number(b) + number(c) + number(d) + number(e) + number(f) + number(g) + number(h) : U32)
    case _: 4294967295

type Edges is Data:
  Edges{times: List<&2,U32>}
  Bad{}

def prepend(ok: Bool, end: U32, edges: Edges) -> Edges:
  match ok edges:
    case True{} Edges{times}: Edges{end <> times}
    case _ _: Bad{}

def stops(lines: List<&2,String>, +time: U32) -> Edges:
  match lines:
    case Nil{}: Edges{[]}
    case "" <> tail: stops(tail,time)
    case x <> tail:
      +ms = elapsed(String.split(x,' '))
      +end = (time + ms * 1000 : U32)
      prepend(((ms < 60000) && (end >= time) : U32),end,stops(tail,end))

def measure(path: String, +start: U32, edges: Edges, codes: Codes) -> IO(Unit):
  match edges:
    case Edges{t <> rest}:
      plan : Plan = Plan{start,t <> rest,codes}
      do IO<Unit>:
        events : File <- IO.try(File,File.open(path,"r"))
        first_chunk : File & Result<&1,&1,U32 & String,String> <- File.read(events,65536)
        input : Input <- unpack(first_chunk)
        stream(16384n,input,Cursor{Log{0,0,[],start,zero(),[]},Thread{},0,0},plan)
    case _: IO.die(Unit,1,"expected nonempty step or phase rows")

def run(args: List<String>) -> IO(Unit):
  match args:
    case _ <> path <> steps <> start <> a <> b <> c <> d <> e <> Nil{}:
      do IO<Unit>:
        f : File <- IO.try(File,File.open(steps,"r"))
        pair : File & Result<&1,&1,U32 & String,String> <- File.read(f,65536)
        text : String <- close(pair)
        +first : U32 = number(start)
        measure(path,first,stops(String.lines(text),first),Codes{number(a),number(b),number(c),number(d),number(e)})
    case _: IO.die(Unit,1,"expected events steps start_us running runnable preempted blocked interrupted")

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    run(args)
