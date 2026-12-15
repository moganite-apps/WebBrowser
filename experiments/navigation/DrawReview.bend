# Offline statistics. All indices are one-based within each process.
import Base
import ./DrawProfile.bend as G
import ./DrawBench.bend as B
import ./Trace.bend as T
import ../redraw/Timing.bend as M
import ../redraw/Review.bend as R
import ../redraw/Check.bend as Q
import ../reader/Review.bend as V

type Clock is Data:
  Native{sample: M.Sample}
  Redraw{draw: U32}

type Record is Data:
  Record{run: U32, index: U32, clock: Clock, parts: G.Parts}

def duration(clock: Clock) -> U32:
  match clock:
    case Native{f}:
      M.drawing(f)
    case Redraw{ms}:
      ms

def read(name: String) -> IO(List<&2,String>):
  do IO<List<&2,String>>:
    f : File <- IO.try(File,File.open("experiments/navigation/profiles/" ++ name ++ ".txt","r"))
    pair : File & Result<&1,&1,U32 & String,String> <- File.read(f,131072)
    data : String <- R.close(pair)
    return String.lines(String.trim(data))

def parse(parts: List<&2,String>) -> G.Parts:
  match parts:
    case a <> b <> c <> d <> e <> Nil{}:
      G.Split{R.number(a),R.number(b),R.number(c),R.number(d),R.number(e)}
    case _:
      G.Control{}

def split(r: Record) -> Bool:
  match r:
    case Record{run,i,ms,G.Control{}}:
      False{}
    case _:
      True{}

def valid(+r: Record, want: Bool) -> Bool:
  Record{run,i,clock,p} = r
  +ms = duration(clock)
  (ms < 999999 : U32) && G.valid(p,ms) && U32.is_eq(Bool.to_u32(split(r)),Bool.to_u32(want))

def decode(fields: List<&2,String>, +line: String, run: U32, +i: U32, step: T.Step,
  k: Record -> U32 -> IO(List<&2,Record>)) -> IO(List<&2,Record>):
  match fields step:
    case index <> key <> route <> times <> detail <> Nil{} T.Step{code,target}:
      +frame = R.sample(String.split(times,'/'))
      +p = parse(String.split(detail,'/'))
      +r : Record = Record{run,i,Native{frame},p}
      canonical = B.format(B.Row{i,code,target,frame,p})
      do IO<List<&2,Record>>:
        Q.assert(String.eq(canonical,line) && valid(r,G.detailed(i)) && (M.total(frame) < 999999 : U32),
          "bad index, action, destination or drawing time")
        k(r,M.total(frame))
    case _ _:
      IO.die(List<&2,Record>,1,"invalid frame")

def frames(steps: List<&2,T.Step>, lines: List<&2,String>, +run: U32, +i: U32,
  sum: U32, wall: U32, acc: List<&2,Record>) -> IO(List<&2,Record>):
  match steps lines:
    case Nil{} Nil{}:
      do IO<List<&2,Record>>:
        Q.assert(U32.is_eq(sum,wall),"whole process trace sum")
        return List.reverse(&2,Record,acc)
    case step <> tail +line <> rest:
      decode(String.split(line,' '),line,run,i,step,r => ms =>
        frames(tail,rest,run,(i + 1 : U32),(sum + ms : U32),wall,r <> acc))
    case _ _:
      IO.die(List<&2,Record>,1,"incomplete trace")

def process(header: List<&2,String>, time: List<&2,String>, mem: List<&2,String>, want: String,
  +run: U32, lines: List<&2,String>) -> IO(List<&2,Record>):
  match header time mem:
    case +mode <> "10" <> start <> total <> Nil{} real <> "real" <> user <> "user" <> sys <> "sys" <> Nil{}
      rss <> "maximum" <> "resident" <> "set" <> "size" <> Nil{}:
      +cpu = (V.seconds(user) + V.seconds(sys) : F32)
      +bytes = R.number(rss)
      +ms = R.number(start)
      do IO<List<&2,Record>>:
        Q.assert(String.eq(mode,want) && ((ms > 0) && (ms < 999999) && (bytes > 1000000) : U32)
          && ((cpu > 0.0) && (cpu < 10000.0) : F32),"wrong launch order or process measurements")
        IO.print("run=" ++ U32.show(run) ++ " " ++ mode ++ " open=" ++ U32.show(ms) ++ " cpu_s=" ++ F32.show(cpu)
          ++ " peak_mib=" ++ F32.show((U32.to_f32(bytes) / 1048576.0 : F32)))
        frames(T.repeat(16n),lines,run,1,0,R.number(total),[])
    case _ _ _:
      IO.die(List<&2,Record>,1,"bad process header")

def launch(lines: List<&2,String>, mode: String, run: U32) -> IO(List<&2,Record>):
  match lines:
    case +header <> +tail:
      process(String.split(header,' '),String.split(Maybe.default(&2,String,List.get(&2,String,tail,176n),""),' '),
        String.split(Maybe.default(&2,String,List.get(&2,String,tail,177n),""),' '),mode,run,List.take(&2,String,tail,176n))
    case _:
      IO.die(List<&2,Record>,1,"missing process")

def isolated(lines: List<&2,String>, +run: U32, +i: U32, acc: List<&2,Record>) -> IO(List<&2,Record>):
  match lines:
    case Nil{}:
      do IO<List<&2,Record>>:
        Q.assert(U32.is_eq(i,257),"incomplete isolated draw series")
        return List.reverse(&2,Record,acc)
    case +line <> rest:
      +fields = String.split(line,' ')
      +ms = R.number(Maybe.default(&2,String,List.get(&2,String,fields,1n),""))
      +p = parse(String.split(Maybe.default(&2,String,List.get(&2,String,fields,2n),""),'/'))
      +r : Record = Record{run,i,Redraw{ms},p}
      do IO<List<&2,Record>>:
        Q.assert(valid(r,True{}) && String.eq(line,U32.show(i) ++ " " ++ U32.show(ms) ++ " " ++ B.detail(p)),
          "invalid isolated draw")
        isolated(rest,run,(i + 1 : U32),r <> acc)

def time(r: Record) -> U32:
  Record{run,i,clock,p} = r
  duration(clock)

def position(r: Record) -> U32:
  Record{run,i,ms,p} = r
  (1 + U32.mod((i - 1 : U32),11) : U32)

def back(r: Record) -> Bool:
  +j = position(r)
  U32.is_eq(j,6) || U32.is_eq(j,8) || U32.is_eq(j,9) || U32.is_eq(j,11)

def target(r: Record) -> Bool:
  U32.is_eq(position(r),9)

def phase(r: Record, key: String) -> U32:
  match r key:
    case Record{run,i,ms,G.Split{a,b,c,d,e}} "glyphs":
      a
    case Record{run,i,ms,G.Split{a,b,c,d,e}} "placement":
      b
    case Record{run,i,ms,G.Split{a,b,c,d,e}} "toolbar":
      c
    case Record{run,i,ms,G.Split{a,b,c,d,e}} "bins":
      d
    case Record{run,i,ms,G.Split{a,b,c,d,e}} "pixels":
      e
    case Record{run,i,ms,G.Split{a,b,c,d,e}} "composition":
      (b + d + e : U32)
    case Record{run,i,Native{f},p} "whole":
      M.total(f)
    case Record{run,i,Native{f},p} "present":
      M.presenting(f)
    case Record{run,i,clock,p} _:
      duration(clock)

def values(rs: List<&2,Record>, +key: String) -> List<&2,U32>:
  match rs:
    case Nil{}:
      []
    case h <> tail:
      phase(h,key) <> values(tail,key)

def metric(+name: String, +rs: List<&2,Record>) -> IO(Unit):
  n = U32.from_nat(List.length(&2,Record,rs))
  IO.print(M.format(name,n,M.stats(values(rs,name))))

def peak(rs: List<&2,Record>, +best: Record) -> Record:
  match rs:
    case Nil{}:
      best
    case +h <> tail:
      peak(tail,Bool.pick(Record,(time(h) > time(best) : U32),h,best))

def describe(r: Record) -> String:
  Record{run,i,clock,p} = r
  "run=" ++ U32.show(run) ++ " frame=" ++ U32.show(i) ++ " draw=" ++ U32.show(duration(clock)) ++ " " ++ B.detail(p)

def summary(label: String, +rs: List<&2,Record>, +count: U32) -> IO(Unit):
  zero : Record = Record{0,0,Redraw{0},G.Control{}}
  do IO<Unit>:
    Q.assert(Nat.is_eq(List.length(&2,Record,rs),U32.to_nat(count)),"unexpected group size")
    IO.print(label ++ " n=" ++ U32.show(count))
    metric("draw",rs)
    metric("glyphs",rs)
    metric("toolbar",rs)
    metric("composition",rs)
    metric("placement",rs)
    metric("bins",rs)
    metric("pixels",rs)
    IO.print("slowest " ++ describe(peak(rs,zero)))

def native(+label: String, +rs: List<&2,Record>, +n: U32) -> IO(Unit):
  +probed = List.filter(~Record,~split,rs)
  +plain = List.filter(~Record,~(r => Bool.not(split(r))),rs)
  +backs = List.filter(~Record,~back,probed)
  +targets = List.filter(~Record,~target,backs)
  +baseline = List.filter(~Record,~target,plain)
  do IO<Unit>:
    IO.print(label ++ " controls")
    metric("all_plain",plain)
    metric("all_split",probed)
    metric("back_plain",List.filter(~Record,~back,plain))
    metric("target_plain",baseline)
    IO.print("target controls")
    metric("whole",baseline)
    metric("present",baseline)
    IO.print("target instrumented")
    metric("whole",targets)
    metric("present",targets)
    summary(label ++ " Back",backs,(n * 32 : U32))
    summary(label ++ " step 9, market to index",targets,(n * 8 : U32))

def first(r: Record) -> Bool:
  Record{run,i,ms,p} = r
  U32.is_eq(i,1)

def tail_rows(xs: List<&2,Record>) -> IO(Unit):
  match xs:
    case Nil{}:
      IO.pure(Unit,Unit{})
    case x <> rest:
      do IO<Unit>:
        IO.print(describe(x))
        tail_rows(rest)

def replay(+label: String) -> IO(Unit):
  do IO<Unit>:
    +xs : List<&2,String> <- read("draw-back-" ++ label)
    Q.assert(Nat.is_eq(List.length(&2,String,xs),768n),"expected three redraw processes")
    a : List<&2,Record> <- isolated(List.take(&2,String,xs,256n),1,1,[])
    b : List<&2,Record> <- isolated(List.take(&2,String,List.drop(&2,String,xs,256n),256n),2,1,[])
    c : List<&2,Record> <- isolated(List.drop(&2,String,xs,512n),3,1,[])
    +all : List<&2,Record> = List.concat(&2,Record,[a,b,c])
    +rest : List<&2,Record> = List.filter(~Record,~(r => Bool.not(first(r))),all)
    IO.print(label ++ " all 768")
    metric("draw",all)
    IO.print(label ++ " first per process")
    tail_rows(List.filter(~Record,~first,all))
    summary(label ++ " repeats 2-256",rest,765)
    IO.print(label ++ " repeated draws >=50 ms")
    tail_rows(List.filter(~Record,~(r => U32.is_ge(time(r),50)),rest))

def main() -> IO(Unit):
  do IO<Unit>:
    +lines : List<&2,String> <- read("draw-phases")
    Q.assert(Nat.is_eq(List.length(&2,String,lines),716n),"expected four runs")
    +a : List<&2,Record> <- launch(lines,"reuse",1)
    +b : List<&2,Record> <- launch(List.drop(&2,String,lines,179n),"reload",2)
    +c : List<&2,Record> <- launch(List.drop(&2,String,lines,358n),"reload",3)
    +d : List<&2,Record> <- launch(List.drop(&2,String,lines,537n),"reuse",4)
    native("reuse",List.append(&2,Record,a,d),2)
    native("reload",List.append(&2,Record,b,c),2)
    native("both",List.concat(&2,Record,[a,b,c,d]),4)
    replay("metal")
    replay("cpu")
