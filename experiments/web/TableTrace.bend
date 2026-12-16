# Run against the stacked and table-aware renderers with the same fonts.
# Each stop has its own process. Samples and checks are outside timing.
import Base
import ./StyleBench.bend as Bench
import ./TextTrace.bend as Trace
import ./TextCount.bend as Count
import ./Browser.bend as B
import ./ImageCheck.bend as I
import ./BrowseCheck.bend as T
import ../navigation/History.bend as H
import ../navigation/Layout.bend as L
import ../navigation/Pages.bend as D
import ../reader/Flow.bend as F
import ../redraw/Check.bend as Q
import ../../../UniiBots/native/window/Png.bend as PNG

def load(kind: String, +cfg: B.Config) -> B.State:
  one = H.visit(H.start(),D.Web{"https://site.test/one"})
  B.land(Bench.reply(Bench.fixture(kind),False{}),Bench.page(B.initial(cfg)),one,cfg,False{})

def stage(stop: String, +s: B.State, cfg: B.Config, fs: F.Fonts) -> IO(Unit):
  match stop:
    case "count": Count.report(s)
    case "sample": PNG.Png.save("build/table-cost/sample.png",T.image(s,fs),2048,1600,1120)
    case part: Trace.paint(part,s,cfg,fs)

def run(kind: String, stop: String, +cfg: B.Config, +fs: F.Fonts) -> IO(Unit):
  match stop:
    case "back": Bench.run(kind,cfg,fs)
    case part:
      do IO<Unit>:
        +s : B.State <- IO.pure(B.State,load(kind,cfg))
        Q.assert(U32.is_eq(L.count(I.layout(s)),30),"expected 30 links")
        stage(part,s,cfg,fs)

def start(args: List<String>, +fs: F.Fonts) -> IO(Unit):
  match args:
    case _ <> +kind <> stop <> Nil{}:
      do IO<Unit>:
        Q.assert(List.contains(~String,~String.eq,["table","single","spaced","tight"],kind),"unknown input")
        run(kind,stop,B.Config{"",fs,800,508,2},fs)
    case _: IO.die(Unit,1,"choose an input and stop")

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    fs : F.Fonts <- F.prepared("build/reader/")
    start(args,fs)
