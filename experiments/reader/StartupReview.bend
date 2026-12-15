# Offline replay. Keep launches distinct from the pooled 32-frame scrolls.
import Base
import ../redraw/Timing.bend as M
import ../redraw/Review.bend as R
import ../redraw/Check.bend as C
import ./Review.bend as V

def load(name: String) -> IO(List<&2, String>):
  do IO<List<&2, String>>:
    f : File <- IO.try(File, File.open("experiments/reader/profiles/" ++ name ++ ".txt", "r"))
    pair : File & Result<&1, &1, U32 & String, String> <- File.read(f, 65536)
    s : String <- R.close(pair)
    return String.lines(String.trim(s))

type Trial is Data:
  Trial{mode: String, values: List<&2, U32>, rows: List<&2, M.Sample>}

def record(want: String, header: List<&2, String>, +rows: List<&2, M.Sample>,
  time: List<&2, String>, mem: List<&2, String>) -> IO(Trial):
  match header time mem:
    case +mode <> "10" <> total <> html <> fonts <> layout <> win <> draw <> show <> scroll <> Nil{}
      real <> "real" <> user <> "user" <> sys <> "sys" <> Nil{}
      bytes <> "maximum" <> "resident" <> "set" <> "size" <> Nil{}:
      +t = R.number(total)
      +a = R.number(html)
      +b = R.number(fonts)
      +c = R.number(layout)
      +d = R.number(win)
      +e = R.number(draw)
      +f = R.number(show)
      +s = R.number(scroll)
      +cpu = (V.seconds(user) + V.seconds(sys) : F32)
      +rss = R.number(bytes)
      first = M.wall(List.take(&2,M.Sample,rows,1n))
      centis = F32.to_u32(F32.round((cpu * 100.0 : F32)))
      do IO<Trial>:
        C.assert(String.eq(mode, want) && V.count(rows), "run order or frame count")
        C.assert(((t < 999999) && (s < 999999) : U32) && U32.is_eq(t,(a + b + c + d + e + f : U32))
          && U32.is_eq(s,M.wall(rows)), "startup or scroll accounting")
        C.assert(((cpu > 0.0) && (cpu < 10000.0) : F32) && (rss > 1000000 : U32), "time or RSS")
        return Trial{mode,[t,a,b,c,d,e,f,first,centis,rss],rows}
    case _ _ _:
      IO.die(Trial,1,"Invalid launch record")

def parse(order: List<&2, String>, lines: List<&2, String>) -> IO(List<&2, Trial>):
  match order lines:
    case Nil{} Nil{}:
      IO.pure(List<&2, Trial>, [])
    case mode <> tail header <> trace <> time <> mem <> rest:
      do IO<List<&2, Trial>>:
        t : Trial <- record(mode, String.split(header,' '), R.line(trace), String.split(time,' '), String.split(mem,' '))
        more : List<&2, Trial> <- parse(tail, rest)
        return t <> more
    case _ _:
      IO.die(List<&2, Trial>,1,"Wrong launch count")

def select(xs: List<&2, Trial>, +name: String) -> List<&2, Trial>:
  match xs:
    case Nil{}:
      []
    case Trial{+m,vs,rows} <> rest:
      head = Bool.pick(List<&2,Trial>, String.eq(m,name), [Trial{m,vs,rows}], [])
      List.append(&2,Trial,head,select(rest,name))

def column(xs: List<&2, Trial>, +index: Nat) -> List<&2, U32>:
  match xs:
    case Nil{}:
      []
    case Trial{m,vs,rows} <> rest:
      Maybe.default(&2,U32,List.get(&2,U32,vs,index),0) <> column(rest,index)

# All groups contain six or eight launches. Average the central two values.
def median(ts: List<&2, Trial>, i: Nat) -> F32:
  +xs = List.sort(~U32, ~U32.is_le, column(ts,i))
  +n = U32.from_nat(List.length(&2,U32,xs))
  a = M.quantile(xs,n,50)
  b = Maybe.default(&2,U32,List.get(&2,U32,xs,U32.to_nat((n / 2 : U32))),0)
  (U32.to_f32((a + b : U32)) / 2.0 : F32)

def peak(ts: List<&2, Trial>, i: Nat) -> U32:
  List.foldl(~&2, ~U32, ~U32, ~U32.max, column(ts,i), 0)

def frames(xs: List<&2, Trial>) -> List<&2, M.Sample>:
  match xs:
    case Nil{}:
      []
    case Trial{m,vs,rows} <> rest:
      List.append(&2,M.Sample,rows,frames(rest))

def show(+mode: String, all: List<&2, Trial>, +n: Nat) -> IO(Unit):
  +ts = select(all,mode)
  +rows = frames(ts)
  slow = List.filter(~M.Sample, ~(s => U32.is_ge(M.total(s),17)), rows)
  do IO<Unit>:
    C.assert(Nat.is_eq(List.length(&2,Trial,ts),n), "wrong mode count")
    IO.print(mode ++ " n=" ++ Nat.show(n) ++ " median_ms=" ++ F32.show(median(ts,0n))
      ++ " max_ms=" ++ U32.show(peak(ts,0n)) ++ " html=" ++ F32.show(median(ts,1n))
      ++ " fonts=" ++ F32.show(median(ts,2n)) ++ " layout=" ++ F32.show(median(ts,3n))
      ++ " window=" ++ F32.show(median(ts,4n)) ++ " paint=" ++ F32.show(median(ts,5n))
      ++ " submit=" ++ F32.show(median(ts,6n)))
    IO.print("first_scroll_ms=" ++ F32.show(median(ts,7n)) ++ " first_max_ms=" ++ U32.show(peak(ts,7n))
      ++ " median_cpu_s=" ++ F32.show((median(ts,8n) / 100.0 : F32))
      ++ " peak_rss_mib=" ++ F32.show((U32.to_f32(peak(ts,9n)) / 1048576.0 : F32))
      ++ " ge17=" ++ Nat.show(List.length(&2,M.Sample,slow)))
    M.summary(rows)

def series(+name: String, order: String, +n: Nat) -> IO(Unit):
  do IO<Unit>:
    lines : List<&2, String> <- load(name)
    +ts : List<&2, Trial> <- parse(String.split(order,' '),lines)
    IO.print(name)
    show("fresh",ts,n)
    show("cache",ts,n)
    Bool.pick(IO(Unit),Nat.is_eq(n,6n),show("ready",ts,n),IO.pure(Unit,Unit{}))

# Times are logged in A/B column order even when B ran first.
def pairs(n: Nat, xs: List<&2,String>, +label: String, +rev: Bool, a: U32, b: U32,
  +count: U32) -> IO(List<&2,String>):
  match n xs:
    case 0n rest:
      do IO<List<&2,String>>:
        IO.print(label ++ " pairs=" ++ U32.show(count)
          ++ " mean_a_ms=" ++ F32.show((U32.to_f32(a) / U32.to_f32(count) : F32))
          ++ " mean_b_ms=" ++ F32.show((U32.to_f32(b) / U32.to_f32(count) : F32)))
        return rest
    case 1n+m line <> tail:
      +fields = String.split(line,' ')
      +x = R.number(Maybe.default(&2,String,List.get(&2,String,fields,2n),""))
      +y = R.number(Maybe.default(&2,String,List.get(&2,String,fields,3n),""))
      expected = label ++ Bool.pick(String,rev," BA "," AB ") ++ U32.show(x) ++ " " ++ U32.show(y)
      do IO<List<&2,String>>:
        C.assert(String.eq(expected,String.join(fields," ")) && ((x < 999999) && (y < 999999) : U32), "pair order or values")
        pairs(m,tail,label,Bool.not(rev),(a + x : U32),(b + y : U32),count)
    case _ _:
      IO.die(List<&2,String>,1,"Missing paired observation")

def paired(+name: String) -> IO(Unit):
  do IO<Unit>:
    lines : List<&2,String> <- load(name)
    IO.print(name)
    rest : List<&2,String> <- pairs(12n,lines,"fonts",False{},0,0,12)
    end : List<&2,String> <- pairs(48n,rest,"paint",False{},0,0,48)
    C.assert(Nat.is_eq(List.length(&2,String,end),0n),"Unexpected pair")

def main() -> IO(Unit):
  do IO<Unit>:
    paired("pairs-cpu")
    paired("pairs-metal")
    series("startup-baseline", "fresh cache cache fresh cache fresh fresh cache cache fresh fresh cache fresh cache cache fresh",8n)
    series("startup-balanced", "ready fresh cache cache fresh ready fresh cache ready ready cache fresh cache ready fresh fresh ready cache",6n)
    series("startup-streamed", "cache ready fresh fresh ready cache ready fresh cache cache fresh ready fresh cache ready ready cache fresh",6n)
