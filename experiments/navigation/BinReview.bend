# Verify paired runs before pooling. Each block includes every frame, including
# the presentation interval and any stalls. Starts and RSS are per process.
import Base
import ./Review.bend as N
import ./DrawReview.bend as G
import ../reader/Review.bend as V
import ../redraw/Timing.bend as M
import ../redraw/Check.bend as Q
import ../redraw/Review.bend as R

type Runs is Data:
  Runs{group: V.Group, peaks: List<&2,U32>}

def empty() -> Runs:
  Runs{V.empty(),[]}

def add(run: Runs, header: String, data: String, time: String, +mem: String, mode: String) -> IO(Runs):
  Runs{group,peaks} = run
  bytes = R.number(Maybe.default(&2,String,List.head(&2,String,String.split(mem,' ')),""))
  do IO<Runs>:
    next : V.Group <- N.accept(String.split(header,' '),String.split(time,' '),
      String.split(mem,' '),mode,R.line(data),group)
    return Runs{next,bytes <> peaks}

def target(xs: List<&2,M.Sample>, +step: U32) -> List<&2,M.Sample>:
  match xs:
    case Nil{}:
      []
    case s <> rest:
      take = Bool.pick(List<&2,M.Sample>,U32.is_eq(step,9),[s],[])
      List.append(&2,M.Sample,take,target(rest,(U32.mod(step,11) + 1 : U32)))

def report(name: String, runs: Runs, +n: U32) -> IO(Unit):
  Runs{V.Group{+rows,+starts,cpu,peak},peaks} = runs
  +index = target(rows,1)
  +rss = List.sort(~U32,~U32.is_le,peaks)
  lo = M.quantile(rss,n,50)
  hi = Maybe.default(&2,U32,List.get(&2,U32,rss,U32.to_nat((n / 2 : U32))),0)
  median = (U32.to_f32((lo + hi : U32)) / 2097152.0 : F32)
  do IO<Unit>:
    Q.assert(Nat.is_eq(List.length(&2,M.Sample,index),U32.to_nat((4 * n : U32))),"return count")
    N.report(name,V.Group{rows,starts,cpu,peak},n)
    IO.print(M.format("opening",n,M.stats(starts)) ++ " median_rss_mib=" ++ F32.show(median))
    IO.print(M.report(~M.drawing,"index_draw",index))
    IO.print(M.report(~M.total,"index_total",index))

def parse(order: List<&2,String>, lines: List<&2,String>, +a: Runs, +b: Runs, +mode: String, +n: U32, +variant: String) -> IO(Unit):
  match order lines:
    case Nil{} Nil{}:
      do IO<Unit>:
        report(mode ++ " original",a,n)
        report(mode ++ " " ++ variant,b,n)
    case +expect <> rest label <> header <> data <> time <> mem <> tail:
      +one = String.eq(expect,variant)
      do IO<Unit>:
        Q.assert(String.eq(label,expect),"launch order")
        +g : Runs <- add(Bool.pick(Runs,one,b,a),header,data,time,mem,mode)
        parse(rest,tail,Bool.pick(Runs,one,a,g),Bool.pick(Runs,one,g,b),mode,n,variant)
    case _ _:
      IO.die(Unit,1,"Missing or extra runs")

def samples(name: String, header: String, line: String) -> IO(List<&2,U32>):
  +xs = List.foldr(~&2,~String,~List<&2,U32>,~(s => tail => R.number(s) <> tail),String.split(line,' '),[])
  do IO<List<&2,U32>>:
    Q.assert(Nat.is_eq(List.length(&2,U32,xs),128n)
      && String.eq(header,M.format(name,128,M.stats(xs))),"isolated counts or statistics")
    return xs

def pooled(lines: List<&2,String>, label: String) -> IO(Unit):
  match lines:
    case a <> ra <> b <> rb <> c <> rc <> d <> rd <> Nil{}:
      do IO<Unit>:
        x : List<&2,U32> <- samples("original",a,ra)
        y : List<&2,U32> <- samples("single",b,rb)
        z : List<&2,U32> <- samples("original",c,rc)
        w : List<&2,U32> <- samples("single",d,rd)
        IO.print(label)
        IO.print(M.format("original",256,M.stats(List.append(&2,U32,x,z))))
        IO.print(M.format("single",256,M.stats(List.append(&2,U32,y,w))))
    case _:
      IO.die(Unit,1,"Expected two processes")

def main() -> IO(Unit):
  +a = String.split("before single single before single before before single",' ')
  +b = String.split("single before before single before single single before",' ')
  do IO<Unit>:
    cpu : List<&2,String> <- G.read("bins-cpu")
    metal : List<&2,String> <- G.read("bins-metal")
    pooled(cpu,"CPU")
    pooled(metal,"Metal")
    lines : List<&2,String> <- G.read("bins-window")
    parse(List.append(&2,String,a,b),lines,empty(),empty(),"reload",8,"single")
    reuse : List<&2,String> <- G.read("bins-reuse")
    parse(List.append(&2,String,b,a),reuse,empty(),empty(),"reuse",8,"single")
    reload : List<&2,String> <- G.read("bins-hybrid")
    parse(String.split("before hybrid hybrid before hybrid before before hybrid "
      ++ "hybrid before before hybrid before hybrid hybrid before",' '),reload,empty(),empty(),"reload",8,"hybrid")
    saved : List<&2,String> <- G.read("bins-hybrid-reuse")
    parse(String.split("hybrid before before hybrid before hybrid hybrid before",' '),
      saved,empty(),empty(),"reuse",4,"hybrid")
