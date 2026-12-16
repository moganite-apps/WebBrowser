# Count characters submitted in visible runs at the benchmark offsets.
# Includes spaces and partially visible lines. Excludes the address bar.
import Base
import ./Browser.bend as B
import ./StyleBench.bend as Bench
import ../navigation/History.bend as H
import ../navigation/Pages.bend as D
import ../navigation/Layout.bend as L
import ../reader/Flow.bend as F

def count(rows: List<&2,F.Line>, +top: U32, acc: Nat) -> Nat:
  match rows:
    case Nil{}: acc
    case F.Line{+y,st,s} <> rest:
      hit = ((y < top + 509) && (y + F.height(st) > top) : U32)
      count(rest,top,Nat.add(acc,Bool.pick(Nat,hit,String.length(s),0n)))

def sample(n: Nat, +rows: List<&2,F.Line>, +top: U32) -> IO(Unit):
  match n:
    case 0n: IO.pure(Unit,Unit{})
    case 1n+m:
      do IO<Unit>:
        IO.print(U32.show(top) ++ " " ++ Nat.show(count(rows,top,0n)))
        sample(m,rows,(top + 64 : U32))

def report(state: B.State) -> IO(Unit):
  B.State{B.Page{m,i,L.Layout{F.Page{x,h,rows},bs,n},r,u},mode,cmd} = state
  sample(17n,rows,0)

def main() -> IO(Unit):
  do IO<Unit>:
    fs : F.Fonts <- F.prepared("build/reader/")
    +cfg : B.Config = B.Config{"",fs,800,508,2}
    one : H.History = H.visit(H.start(),D.Web{"https://site.test/one"})
    report(B.land(Bench.reply(Bench.fixture("inline"),False{}),Bench.page(B.initial(cfg)),one,cfg,False{}))
