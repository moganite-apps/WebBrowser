# Replay the workload swap offscreen and the GPU span swap in native windows.
import Base
import ./DrawReview.bend as D
import ./BinReview.bend as V
import ./OpenReview.bend as O
import ../redraw/Review.bend as R
import ../redraw/Timing.bend as M
import ../redraw/Check.bend as Q

# Each letter selects the first or second variant. Two launches per pair.
def order() -> List<&2,String>:
  String.split("a b b a b a a b b a a b a b b a",' ')

def label(+i: U32) -> String:
  U32.show((i / 2 + 1 : U32)) ++ Bool.pick(String,U32.is_zero(U32.mod(i,2))," idle"," next")

type Probe is Data:
  Probe{gpu: String, idle: Bool, flat: Bool, prep: U32, first: U32, next: U32, last: U32}

def span(p: Probe) -> String:
  Probe{gpu,x,y,a,b,c,d} = p
  gpu

def idle(p: Probe) -> Bool:
  Probe{gpu,x,y,a,b,c,d} = p
  x

def flat(p: Probe) -> Bool:
  Probe{gpu,x,y,a,b,c,d} = p
  y

def values(p: Probe, column: U32) -> U32:
  Probe{gpu,x,y,a,b,c,d} = p
  match column:
    case 0:
      a
    case 1:
      b
    case 2:
      c
    case _:
      d

def metric(xs: List<&2,Probe>, +column: U32) -> List<&2,U32>:
  match xs:
    case Nil{}:
      []
    case p <> tail:
      values(p,column) <> metric(tail,column)

def report(name: String, +xs: List<&2,Probe>) -> IO(Unit):
  +n = U32.from_nat(List.length(&2,Probe,xs))
  do IO<Unit>:
    Q.assert(Bool.not(U32.is_zero(n)),"empty group")
    IO.print(name ++ " n=" ++ U32.show(n))
    IO.print(M.format("prepare",n,M.stats(metric(xs,0))))
    IO.print(M.format("first",n,M.stats(metric(xs,1))))
    IO.print(M.format("second",n,M.stats(metric(xs,2))))
    IO.print(M.format("repeat_index",n,M.stats(metric(xs,3))))

def probe(words: List<&2,String>, +prefix: String, cold: Bool, +is_flat: Bool) -> IO(Probe):
  match words:
    case gpu <> mode <> "10" <> prep <> a <> b <> c <> Nil{}:
      +x = R.number(prep)
      +y = R.number(a)
      +z = R.number(b)
      +w = R.number(c)
      do IO<Probe>:
        Q.assert(String.eq(gpu,prefix)
          && String.eq(mode,Bool.pick(String,is_flat,"flat","index"))
          && (U32.max(U32.max(x,y),U32.max(z,w)) < 999999 : U32),"offscreen order or time")
        return Probe{prefix,cold,is_flat,x,y,z,w}
    case _:
      IO.die(Probe,1,"invalid probe record")

def paired(words: List<&2,String>, prefix: String, +i: U32, is_flat: Bool) -> IO(Probe):
  match words:
    case gpu <> pair <> slot <> data:
      do IO<Probe>:
        Q.assert(String.eq(pair ++ " " ++ slot,label(i)),"wrong offscreen pair or slot")
        probe(gpu <> data,prefix,U32.is_zero(U32.mod(i,2)),is_flat)
    case _:
      IO.die(Probe,1,"missing pair header")

def series(keys: List<&2,String>, lines: List<&2,String>, +gpu: String, +i: U32,
  +xs: List<&2,Probe>) -> IO(List<&2,String>):
  match keys lines:
    case Nil{} rest:
      do IO<List<&2,String>>:
        IO.print("Offscreen gpu=" ++ gpu)
        report("flat first",List.filter(~Probe,~flat,xs))
        report("index first",List.filter(~Probe,~(p => Bool.not(flat(p))),xs))
        report("after pause",List.filter(~Probe,~idle,xs))
        report("immediate",List.filter(~Probe,~(p => Bool.not(idle(p))),xs))
        return rest
    case key <> tail line <> more:
      do IO<List<&2,String>>:
        p : Probe <- paired(String.split(line,' '),gpu,i,String.eq(key,"a"))
        series(tail,more,gpu,(i + 1 : U32),p <> xs)
    case _ _:
      IO.die(List<&2,String>,1,"missing probe")

def sweep(keys: List<&2,String>, lines: List<&2,String>, +xs: List<&2,Probe>) -> IO(Unit):
  match keys lines:
    case Nil{} Nil{}:
      do IO<Unit>:
        IO.print("Back-to-back flat first")
        report("512MB",List.filter(~Probe,~(p => String.eq(span(p),"512MB")),xs))
        report("1GB",List.filter(~Probe,~(p => String.eq(span(p),"1GB")),xs))
        report("2GB",List.filter(~Probe,~(p => String.eq(span(p),"2GB")),xs))
        report("on",List.filter(~Probe,~(p => String.eq(span(p),"on")),xs))
    case key <> rest line <> more:
      do IO<Unit>:
        p : Probe <- probe(String.split(line,' '),key,False{},True{})
        sweep(rest,more,p <> xs)
    case _ _:
      IO.die(Unit,1,"incomplete or extra GPU span records")

def window(+name: String, +rows: List<&2,O.Launch>, runs: V.Runs) -> IO(Unit):
  +cold = List.filter(~O.Launch,~O.idle,rows)
  +warm = List.filter(~O.Launch,~(x => Bool.not(O.idle(x))),rows)
  do IO<Unit>:
    Q.assert(Nat.is_eq(List.length(&2,O.Launch,cold),4n)
      && Nat.is_eq(List.length(&2,O.Launch,warm),4n),"unbalanced window sample")
    O.stages(name,rows)
    O.metric(O.OpeningMs{},"opening_idle",cold)
    O.metric(O.OpeningMs{},"opening_next",warm)
    O.metric(O.ThroughFocusMs{},"through_focus_idle",cold)
    O.metric(O.ThroughFocusMs{},"through_focus_next",warm)
    V.report(name,runs,8)

def windows(keys: List<&2,String>, lines: List<&2,String>, +i: U32, +a: V.Runs, +b: V.Runs,
  +left: List<&2,O.Launch>, +right: List<&2,O.Launch>) -> IO(Unit):
  match keys lines:
    case Nil{} Nil{}:
      do IO<Unit>:
        window("gpu=on",left,a)
        window("gpu=512MB",right,b)
    case key <> rest tag <> +header <> data <> cuts <> time <> mem <> tail:
      +small = String.eq(key,"b")
      name = Bool.pick(String,small,"512MB","on")
      do IO<Unit>:
        Q.assert(String.eq(tag,label(i) ++ " " ++ name),"wrong window slot or GPU span")
        row : O.Launch <- O.read(String.split(cuts,' '),String.split(header,' '),U32.is_zero(U32.mod(i,2)),True{})
        +g : V.Runs <- V.add(Bool.pick(V.Runs,small,b,a),header,data,time,mem,"bins")
        +added : List<&2,O.Launch> = row <> Bool.pick(List<&2,O.Launch>,small,right,left)
        windows(rest,tail,(i + 1 : U32),Bool.pick(V.Runs,small,a,g),Bool.pick(V.Runs,small,g,b),
          Bool.pick(List<&2,O.Launch>,small,left,added),Bool.pick(List<&2,O.Launch>,small,added,right))
    case _ _:
      IO.die(Unit,1,"incomplete or extra window records")

# Independent launches with a clock in the parent process. The three
# consecutive intervals are process setup, opening and first focus.
def setup(s: M.Sample) -> U32:
  M.Sample{a,b,c,d} = s
  a

def submitted(s: M.Sample) -> U32:
  M.Sample{a,b,c,d} = s
  (a + b : U32)

def full(name: String, +xs: List<&2,M.Sample>) -> IO(Unit):
  do IO<Unit>:
    Q.assert(Nat.is_eq(List.length(&2,M.Sample,xs),4n),"missing process")
    IO.print("From process launch gpu=" ++ name)
    IO.print(M.report(~setup,"before_fonts",xs))
    IO.print(M.report(~submitted,"through_submit",xs))
    IO.print(M.report(~M.total,"through_focus",xs))

def processes(keys: List<&2,String>, lines: List<&2,String>, +a: List<&2,M.Sample>, +b: List<&2,M.Sample>) -> IO(Unit):
  match keys lines:
    case Nil{} Nil{}:
      do IO<Unit>:
        full("on",a)
        full("512MB",b)
    case key <> rest gpu <> +header <> data <> cuts <> prefix <> tail:
      +small = String.eq(key,"b")
      +before = R.number(prefix)
      +frames = R.line(data)
      do IO<Unit>:
        +row : O.Launch <- O.read(String.split(cuts,' '),String.split(header,' '),False{},True{})
        +ms : U32 = O.field(row,O.OpeningMs{})
        Q.assert(String.eq(gpu,Bool.pick(String,small,"512MB","on")) && (before < 999999 : U32)
          && Nat.is_eq(List.length(&2,M.Sample,frames),44n) && (M.wall(frames) < 999999 : U32)
          && String.eq(header,"bins 10 " ++ U32.show(ms) ++ " " ++ U32.show(M.wall(frames))),"process clock or trace")
        +s : M.Sample = M.Sample{before,ms,O.field(row,O.FocusMs{}),0}
        processes(rest,tail,Bool.pick(List<&2,M.Sample>,small,a,s <> a),Bool.pick(List<&2,M.Sample>,small,s <> b,b))
    case _ _:
      IO.die(Unit,1,"incomplete or extra processes")

def main() -> IO(Unit):
  +short = List.take(&2,String,order(),8n)
  +sizes = String.split("on 512MB 2GB 1GB 512MB 1GB on 2GB 1GB 2GB 512MB on 2GB on 1GB 512MB",' ')
  do IO<Unit>:
    a : List<&2,String> <- D.read("metal-probe")
    b : List<&2,String> <- series(order(),a,"on",0,[])
    c : List<&2,String> <- series(short,b,"512MB",0,[])
    d : List<&2,String> <- series(short,c,"off",0,[])
    Q.assert(Nat.is_eq(List.length(&2,String,d),0n),"extra probe")
    sizes_log : List<&2,String> <- D.read("metal-size")
    sweep(List.append(&2,String,sizes,List.reverse(&2,String,sizes)),sizes_log,[])
    lines : List<&2,String> <- D.read("metal-window")
    windows(order(),lines,0,V.empty(),V.empty(),[],[])
    starts : List<&2,String> <- D.read("metal-start")
    processes(short,starts,[],[])
