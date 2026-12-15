# Replay chronological pairs. A pair must be complete and use both modes.
import Base
import ./BinReview.bend as V
import ./DrawReview.bend as D
import ./DrawProfile.bend as G
import ./DrawBench.bend as A
import ./Review.bend as N
import ./Trace.bend as T
import ../redraw/Review.bend as R
import ../redraw/Timing.bend as M
import ../redraw/Profile.bend as P
import ../redraw/Check.bend as Q

type Launch is Data:
  Launch{cold: Bool, bins: Bool, ms: U32, setup: M.Sample, open: M.Sample, parts: G.Parts, focus: M.Sample}

def read(fields: List<&2,String>, header: List<&2,String>, cold: Bool, bins: Bool) -> IO(Launch):
  match fields header:
    case fonts <> window <> scale <> layout <> +open <> +draw <> +focus <> Nil{}
      mode <> workers <> startup <> total <> Nil{}:
      +a : M.Sample = M.Sample{R.number(fonts),R.number(window),R.number(scale),R.number(layout)}
      +b = R.sample(String.split(open,'/'))
      +p = D.parse(String.split(draw,'/'))
      +f = R.sample(String.split(focus,'/'))
      +ms = R.number(startup)
      do IO<Launch>:
        Q.assert(String.eq(P.raw(b),open) && String.eq(A.detail(p),draw) && String.eq(P.raw(f),focus)
          && Bool.not(String.eq(draw,"-")) && G.valid(p,M.drawing(b)) && (M.total(f) < 999999 : U32)
          && U32.is_eq(ms,(M.total(a) + M.total(b) : U32)),"invalid opening or focus time")
        return Launch{cold,bins,ms,a,b,p,f}
    case _ _:
      IO.die(Launch,1,"missing timing fields")

type Column is Data:
  OpeningMs{}
  FontsMs{}
  WindowMs{}
  ScaleMs{}
  LayoutMs{}
  DrawingMs{}
  PresentMs{}
  FocusMs{}
  FocusDrawMs{}
  FocusPresentMs{}
  ThroughFocusMs{}
  BinsMs{}
  PixelsMs{}

def field(row: Launch, key: Column) -> U32:
  Launch{cold,bins,ms,M.Sample{fonts,window,scale,layout},M.Sample{prep,draw,present,events},p,focus} = row
  match key:
    case OpeningMs{}:
      ms
    case FontsMs{}:
      fonts
    case WindowMs{}:
      window
    case ScaleMs{}:
      scale
    case LayoutMs{}:
      layout
    case DrawingMs{}:
      draw
    case PresentMs{}:
      present
    case FocusMs{}:
      M.total(focus)
    case FocusDrawMs{}:
      M.drawing(focus)
    case FocusPresentMs{}:
      M.presenting(focus)
    case ThroughFocusMs{}:
      (ms + M.total(focus) : U32)
    case BinsMs{}:
      D.phase(D.Record{0,0,D.Redraw{draw},p},"bins")
    case PixelsMs{}:
      D.phase(D.Record{0,0,D.Redraw{draw},p},"pixels")

def values(xs: List<&2,Launch>, +key: Column) -> List<&2,U32>:
  match xs:
    case Nil{}:
      []
    case l <> rest:
      field(l,key) <> values(rest,key)

def metric(key: Column, label: String, +xs: List<&2,Launch>) -> IO(Unit):
  IO.print(M.format(label,U32.from_nat(List.length(&2,Launch,xs)),M.stats(values(xs,key))))

def idle(l: Launch) -> Bool:
  Launch{c,b,t,r,o,p,f} = l
  c

def optimized(l: Launch) -> Bool:
  Launch{c,b,t,r,o,p,f} = l
  b

def stages(label: String, +xs: List<&2,Launch>) -> IO(Unit):
  do IO<Unit>:
    IO.print(label ++ " n=" ++ Nat.show(List.length(&2,Launch,xs)))
    metric(OpeningMs{},"opening",xs)
    metric(FontsMs{},"fonts",xs)
    metric(WindowMs{},"window",xs)
    metric(ScaleMs{},"scale",xs)
    metric(LayoutMs{},"layout",xs)
    metric(DrawingMs{},"drawing",xs)
    metric(BinsMs{},"bins",xs)
    metric(PixelsMs{},"pixels",xs)
    metric(PresentMs{},"present",xs)
    metric(FocusMs{},"focus",xs)
    metric(FocusDrawMs{},"focus_draw",xs)
    metric(FocusPresentMs{},"focus_present",xs)
    metric(ThroughFocusMs{},"through_focus",xs)

def finish(+xs: List<&2,Launch>, a: V.Runs, b: V.Runs, +n: U32) -> IO(Unit):
  +base = List.filter(~Launch,~(l => Bool.not(optimized(l))),xs)
  +fast = List.filter(~Launch,~optimized,xs)
  do IO<Unit>:
    Q.assert(U32.is_eq(U32.from_nat(List.length(&2,Launch,xs)),(2 * n : U32)),"missing pair")
    stages("after pause",List.filter(~Launch,~idle,xs))
    stages("immediate",List.filter(~Launch,~(l => Bool.not(idle(l))),xs))
    stages("original",base)
    stages("bins",fast)
    V.report("original",a,n)
    V.report("bins",b,n)

def parse(order: List<&2,String>, lines: List<&2,String>, +a: V.Runs, +b: V.Runs,
  rows: List<&2,Launch>, +i: U32, +n: U32) -> IO(Unit):
  match order lines:
    case Nil{} Nil{}:
      finish(rows,a,b,n)
    case +mode <> rest label <> +header <> data <> cuts <> time <> mem <> tail:
      +cold = U32.is_zero(U32.mod(i,2))
      +fast = String.eq(mode,"bins")
      slot = Bool.pick(String,cold,"idle","next")
      do IO<Unit>:
        Q.assert(String.eq(label,U32.show((i / 2 + 1 : U32)) ++ " " ++ slot),"wrong pair or slot")
        row : Launch <- read(String.split(cuts,' '),String.split(header,' '),cold,fast)
        +g : V.Runs <- V.add(Bool.pick(V.Runs,fast,b,a),header,data,time,mem,mode)
        parse(rest,tail,Bool.pick(V.Runs,fast,a,g),Bool.pick(V.Runs,fast,g,b),row <> rows,(i + 1 : U32),n)
    case _ _:
      IO.die(Unit,1,"incomplete or extra traces")

def group(lines: List<&2,String>, want: String) -> IO(List<&2,M.Sample>):
  match lines:
    case mode <> data <> draw <> present <> other <> total <> back <> scroll <> Nil{}:
      +xs = R.line(data)
      +steps = T.repeat(8n)
      do IO<List<&2,M.Sample>>:
        Q.assert(String.eq(mode,want) && Nat.is_eq(List.length(&2,M.Sample,xs),88n),"steady mode or size")
        Q.assert(String.eq(draw,M.report(~M.drawing,"draw",xs))
          && String.eq(present,M.report(~M.presenting,"present",xs))
          && String.eq(other,M.report(~M.other,"other",xs))
          && String.eq(total,M.report(~M.total,"total",xs))
          && String.eq(back,M.report(~M.total,"back",N.select(steps,xs,63234)))
          && String.eq(scroll,M.report(~M.total,"scroll",N.select(steps,xs,63233))),"steady statistics")
        return xs
    case _:
      IO.die(List<&2,M.Sample>,1,"incomplete group")

def window(lines: List<&2,String>, gpu: String, +first: String, +offset: Nat) -> IO(List<&2,M.Sample>):
  match lines:
    case backend <> order <> +rest:
      +offset_rows = List.drop(&2,String,rest,8n)
      do IO<List<&2,M.Sample>>:
        Q.assert(String.eq(backend,gpu ++ "-" ++ first) && String.eq(order,first ++ " first"),"window order")
        a : List<&2,M.Sample> <- group(List.take(&2,String,rest,8n),"original")
        b : List<&2,M.Sample> <- group(List.take(&2,String,offset_rows,8n),"bins")
        return Bool.pick(List<&2,M.Sample>,Nat.is_eq(offset,0n),a,b)
    case _:
      IO.die(List<&2,M.Sample>,1,"incomplete window")

def steady(+lines: List<&2,String>, +gpu: String, +first: Nat, +second: Nat, +index: Nat) -> IO(Unit):
  do IO<Unit>:
    a : List<&2,M.Sample> <- window(List.drop(&2,String,lines,first),gpu,"original",index)
    b : List<&2,M.Sample> <- window(List.drop(&2,String,lines,second),gpu,"bins",index)
    +xs : List<&2,M.Sample> = List.append(&2,M.Sample,a,b)
    IO.print("Steady gpu=" ++ gpu ++ Bool.pick(String,Nat.is_eq(index,0n)," original"," bins"))
    M.summary(xs)
    IO.print(M.report(~M.total,"back",N.select(T.repeat(16n),xs,63234)))
    IO.print(M.report(~M.total,"scroll",N.select(T.repeat(16n),xs,63233)))

def main() -> IO(Unit):
  do IO<Unit>:
    IO.print("Metal")
    lines : List<&2,String> <- D.read("opening-metal")
    parse(String.split("original bins bins original bins original original bins "
      ++ "bins original original bins original bins bins original",' '),lines,V.empty(),V.empty(),[],0,8)
    IO.print("CPU rasterization")
    cpu : List<&2,String> <- D.read("opening-cpu")
    parse(String.split("bins original original bins original bins bins original",' '),
      cpu,V.empty(),V.empty(),[],0,4)
    +mixed : List<&2,String> <- D.read("opening-steady")
    Q.assert(Nat.is_eq(List.length(&2,String,mixed),72n),"expected four windows")
    steady(mixed,"on",0n,54n,0n)
    steady(mixed,"on",0n,54n,1n)
    steady(mixed,"off",36n,18n,0n)
    steady(mixed,"off",36n,18n,1n)
