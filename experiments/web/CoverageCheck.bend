# Independent reference for repeated labels. Rasterize each line from
# its own style, bypassing both the previous frame and within-frame reuse.
import Base
import ./View.bend as V
import ./Browser.bend as B
import ./BrowseCheck.bend as T
import ./ImageCheck.bend as I
import ./StyleBench.bend as Bench
import ../navigation/Layout.bend as L
import ../navigation/History.bend as H
import ../reader/Flow.bend as F
import ../reader/Paint.bend as R
import ../redraw/Check.bend as Q

def fresh(xs: List<&2,F.Line>, +lo: U32, +hi: U32, +u: U32, +index: U32) -> List<&2,R.Run>:
  match xs:
    case Nil{}: []
    case F.Line{+y,+st,s} <> rest:
      hit = ((y < hi) && (y + F.height(st) > lo) : U32)
      one more = R.visible(hit,index,st,s,u,[])
        fresh(rest,lo,hi,u,(index + 1 : U32))
      List.append(&2,R.Run,one,more)

def runs(l: L.Layout, +lo: U32, u: U32) -> List<&2,R.Run>:
  L.Layout{F.Page{x,h,lines},boxes,n} = l
  fresh(lines,lo,(lo + 509 : U32),u,0)

def check(+s: B.State, f: V.Frame, fs: F.Fonts, +u: U32) -> IO(Unit):
  +w = (800 * u : U32)
  +h = (560 * u : U32)
  +depth = R.depth(w,h)
  old = runs(I.layout(s),F32.to_u32(H.scroll(T.history(s))),u)
  ps = V.commands(s,fs,u,w,h,old)
  expected = V.raster(False{},depth,ps,w,h)
  Q.assert(U32.is_zero(Q.diff(6n+depth,T.pixels(f),expected,0,0,w,h)),"glyph coverage mismatch")

def styles() -> String:
  "<style>body{margin:0}td{font-size:15px;line-height:24px}.red{color:red}.bold{font-weight:bold}"
    ++ ".big{font-size:17px}.tall{line-height:31px}a{color:black}</style><body><table>"
    ++ "<tr><td>São</td><td class='bold'>São</td><td class='red'>São</td><td>São</td></tr>"
    ++ "<tr><td class='tall'>São</td><td class='big'>São</td><td><a href='/a'>São</a></td><td>São</td></tr>"
    ++ "<tr><td><a href='/b'>São</a></td><td><strong>São</strong> São</td><td>São</td><td>Sol</td></tr></table></body>"

def cycle(n: Nat, +s: B.State, +f: V.Frame, +cfg: B.Config, +fs: F.Fonts, +dy: F32) -> IO(Unit):
  match n:
    case 0n: check(s,f,fs,2)
    case 1n+m:
      do IO<Unit>:
        check(s,f,fs,2)
        +moved : B.State <- B.control(T.page(s),Scroll{240.0,300.0,0.0,dy},cfg,False{})
        next : V.Frame <- IO.pure(V.Frame,I.advance(s,moved,fs,f))
        cycle(m,moved,next,cfg,fs,dy)

def sample(+fs: F.Fonts, +u: U32) -> IO(Unit):
  +cfg : B.Config = B.Config{"",fs,800,508,u}
  +s = I.open(styles(),cfg)
  do IO<Unit>:
    Q.assert(U32.is_eq(L.count(I.layout(s)),2),"repeated links")
    check(s,V.draw(s,fs,u,(800 * u : U32),(560 * u : U32),True{},[]),fs,u)

def main() -> IO(Unit):
  do IO<Unit>:
    +fs : F.Fonts <- F.prepared("build/reader/")
    +cfg : B.Config = B.Config{"",fs,800,508,2}
    sample(fs,1)
    sample(fs,2)
    +s : B.State <- IO.pure(B.State,I.open(Bench.fixture("table"),cfg))
    cycle(16n,s,Bench.draw(s,fs,[]),cfg,fs,(0.0 - 128.0 : F32))
    IO.print("PASS independent glyphs at both scales and all 17 table positions")
