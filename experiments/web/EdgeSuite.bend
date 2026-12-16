import Base
import ./GridCheck.bend as Grid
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
    Scroll.main()
    Table.scroll(cfg,fs)
    SVG.verify(cfg,fs)
    Photos.synthetic(fs)
    Photos.captured(fs)
