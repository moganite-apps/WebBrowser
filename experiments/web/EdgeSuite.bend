import Base
import ./GridCheck.bend as Grid
import ./GridProbe.bend as Probe
import ./GridBench.bend as Cards
import ./ScrollCheck.bend as Scroll
import ./TableCheck.bend as Table
import ./PhotoScrollCheck.bend as Photos
import ./SvgPageCheck.bend as SVG
import ./Browser.bend as B
import ../reader/Flow.bend as F

def main() -> IO(Unit):
  do IO<Unit>:
    +fs : F.Fonts <- F.prepared("build/reader/")
    +cfg : B.Config = B.Config{"",fs,800,508,2}
    Grid.main()
    Scroll.sample(Cards.page("grid"),fs,1600,1120,2,Probe.turns(4n))
    Scroll.sample(Cards.page("flex"),fs,1600,1120,2,Probe.turns(4n))
    IO.print("PASS all 256 Grid and Flexbox frames against full draws")
    Scroll.main()
    Table.scroll(cfg,fs)
    SVG.verify(cfg,fs)
    Photos.synthetic(fs)
    Photos.captured(fs)
