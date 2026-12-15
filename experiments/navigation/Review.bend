# Six balanced runs, plus the seventh completed run. Never fill in an interrupted trace.
import Base
import ./Trace.bend as T
import ../reader/Review.bend as V
import ../redraw/Review.bend as R
import ../redraw/Check.bend as Q
import ../redraw/Timing.bend as M

def accept(header: List<&2,String>, time: List<&2,String>, mem: List<&2,String>,
  want: String, +rows: List<&2,M.Sample>, g: V.Group) -> IO(V.Group):
  match header time mem:
    case mode <> "10" <> start <> total <> Nil{}
      real <> "real" <> user <> "user" <> sys <> "sys" <> Nil{}
      bytes <> "maximum" <> "resident" <> "set" <> "size" <> Nil{}:
      +cpu = (V.seconds(user) + V.seconds(sys) : F32)
      +rss = R.number(bytes)
      +ms = R.number(start)
      +wall = R.number(total)
      do IO<V.Group>:
        Q.assert(String.eq(mode,want) && Nat.is_eq(List.length(&2,M.Sample,rows),44n),"order or count")
        Q.assert(U32.is_eq(M.wall(rows),wall) && ((wall < 999999) && (ms < 999999) && (ms > 0) : U32),"time accounting")
        Q.assert(((cpu > 0.0) && (cpu < 10000.0) : F32) && (rss > 1000000 : U32),"CPU or RSS")
        return V.add(g,rows,ms,cpu,rss)
    case _ _ _:
      IO.die(V.Group,1,"Invalid run")

def select(xs: List<&2,T.Step>, rows: List<&2,M.Sample>, +key: U32) -> List<&2,M.Sample>:
  match xs rows:
    case T.Step{n,to} <> tail s <> rest:
      head = Bool.pick(List<&2,M.Sample>,U32.is_eq(n,key),[s],[])
      List.append(&2,M.Sample,head,select(tail,rest,key))
    case _ _:
      []

def setup(s: M.Sample) -> U32:
  M.Sample{a,b,c,d} = s
  a

def report(name: String, g: V.Group, +n: U32) -> IO(Unit):
  V.Group{+rows,starts,cpu,rss} = g
  +sorted = List.sort(~U32,~U32.is_le,starts)
  lo = M.quantile(sorted,n,50)
  hi = Maybe.default(&2,U32,List.get(&2,U32,sorted,U32.to_nat((n / 2 : U32))),0)
  mid = (U32.to_f32((lo + hi : U32)) / 2.0 : F32)
  +steps = T.repeat(U32.to_nat((4 * n : U32)))
  +back = select(steps,rows,63234)
  +forward = select(steps,rows,63235)
  +open = select(steps,rows,13)
  +down = select(steps,rows,63233)
  slow = List.filter(~M.Sample,~(s => U32.is_ge(M.total(s),17)),rows)
  do IO<Unit>:
    Q.assert(Nat.is_eq(List.length(&2,M.Sample,rows),U32.to_nat((44 * n : U32)))
      && Nat.is_eq(List.length(&2,U32,sorted),U32.to_nat(n)),"incomplete mode")
    Q.assert(Nat.is_eq(List.length(&2,M.Sample,back),U32.to_nat((16 * n : U32)))
      && Nat.is_eq(List.length(&2,M.Sample,forward),U32.to_nat((8 * n : U32)))
      && Nat.is_eq(List.length(&2,M.Sample,open),U32.to_nat((8 * n : U32)))
      && Nat.is_eq(List.length(&2,M.Sample,down),U32.to_nat((8 * n : U32))),"wrong action mix")
    IO.print(name ++ " frames=" ++ U32.show((44 * n : U32)) ++ " median_open_ms=" ++ F32.show(mid)
      ++ " max_open_ms=" ++ U32.show(M.quantile(sorted,n,100))
      ++ " mean_cpu_s=" ++ F32.show((cpu / U32.to_f32(n) : F32)) ++ " peak_rss_mib=" ++ F32.show((U32.to_f32(rss) / 1048576.0 : F32))
      ++ " ge17=" ++ Nat.show(List.length(&2,M.Sample,slow)))
    IO.print(M.report(~setup,"back_setup",back))
    IO.print(M.report(~M.drawing,"back_draw",back))
    IO.print(M.report(~M.presenting,"back_present",back))
    IO.print(M.report(~M.total,"back",back))
    IO.print(M.report(~M.total,"forward",forward))
    IO.print(M.report(~M.total,"link",open))
    IO.print(M.report(~M.total,"scroll",down))
    M.summary(rows)

def parse(order: List<&2,String>, lines: List<&2,String>, +a: V.Group, +b: V.Group) -> IO(Unit):
  match order lines:
    case Nil{} header <> data <> time <> mem <> Nil{}:
      do IO<Unit>:
        extra : V.Group <- accept(String.split(header,' '),String.split(time,' '),String.split(mem,' '),
          "reload",R.line(data),a)
        report("reload",a,3)
        report("reuse",b,3)
        report("reload_including_unpaired",extra,4)
    case +mode <> tail header <> data <> time <> mem <> rest:
      +keep = String.eq(mode,"reuse")
      do IO<Unit>:
        +g : V.Group <- accept(String.split(header,' '),String.split(time,' '),String.split(mem,' '),
          mode,R.line(data),Bool.pick(V.Group,keep,b,a))
        parse(tail,rest,Bool.pick(V.Group,keep,a,g),Bool.pick(V.Group,keep,g,b))
    case _ _:
      IO.die(Unit,1,"Expected seven complete runs")

def main() -> IO(Unit):
  do IO<Unit>:
    f : File <- IO.try(File,File.open("experiments/navigation/profiles/standard.txt","r"))
    pair : File & Result<&1,&1,U32 & String,String> <- File.read(f,65536)
    data : String <- R.close(pair)
    parse(String.split("reload reuse reuse reload reuse reload",' '),
      String.lines(String.trim(data)),V.empty(),V.empty())
