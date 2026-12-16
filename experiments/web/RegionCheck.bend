# Compare full pixels to the independent binner and original tile renderer.
# A 4 px mask may straddle two or four regions. Alternate colours and
# alpha so reordered commands change the overlap.
import Base
import ./Regions.bend as Regions
import ./View.bend as V
import ../reader/Paint.bend as R
import ../redraw/Check.bend as Q
import ../../../UniiBots/native/window/Draw.bend as D

def ink(n: Nat, +x: U32, +y: U32, +i: U32, rest: D.Prims) -> D.Prims:
  match n:
    case 0n: rest
    case 1n+m:
      a = (x + i % 5 : U32)
      b = (y + (i / 5) % 5 : U32)
      red = Bool.pick(F32,U32.is_zero((i % 2 : U32)),1.0,0.0)
      D.PBlk{a,b,4278190335,16776960,4294967295,2147483647,red,0.2,0.6,0.55,ink(m,x,y,(i + 1 : U32),rest)}

def edges(n: Nat, +edge: U32, +w: U32, +h: U32) -> IO(Unit):
  +k = R.depth(w,h)
  +x = (edge + 1020 : U32)
  +f = U32.to_f32(edge)
  bg : D.Prims = D.PGrd{0.0,0.0,2048.0,2048.0,0.0,0.9,0.8,0.7,0.00005,0.00004,0.00003,D.PNil{}}
  shadow : D.Prims = D.PShd{f,f,14.0,24.0,2.0,5.0,0.0,0.0,0.0,0.7,bg}
  +p = (f - 3.0 : F32)
  start : D.Prims = D.PBeg{p,p,9.0,8.0,2.0,shadow}
  clip : D.Prims = D.PEnd{p,p,9.0,8.0,2.0,ink(n,x,x,0,start)}
  box : D.Prims = D.PBox{p,f,7.0,7.0,1.0,0.4,0.9,0.7,0.75,clip}
  +ps = ink(7n,1021,1021,2,ink(65n,x,1086,4,ink(3n,x,x,3,box)))
  ref = V.raster(False{},k,ps,w,h)
  fast = V.raster(True{},k,ps,w,h)
  Q.assert(U32.is_zero(Q.diff(6n+k,fast,ref,0,0,w,h)),"coverage near a boundary")

# A scrolled line can have a negative Y offset in unsigned arithmetic.
# Compare to moving all masks first, including the toolbar cutoff and
# partial right and bottom regions.
def shifted() -> IO(Unit):
  +ps = ink(65n,1021,1162,0,ink(65n,1022,1166,0,ink(3n,1030,1336,0,D.PNil{})))
  +bg : D.Prims = D.PBox{0.0,0.0,521.0,275.0,0.0,0.8,0.7,0.6,1.0,D.PNil{}}
  moved = D.Prims.move(ps,0.0,0.0,1536,984,1.0,1024,1128,1545,1299,bg)
  index = Regions.layer(ps,Regions.At{512,(0 - 40 : U32),1128},Regions.build(bg))
  ref = V.raster(False{},4n,moved,521,275)
  fast = V.area(4n,False{},index,0,0,521,275)
  Q.assert(U32.is_zero(Q.diff(10n,fast,ref,0,0,521,275)),"translating scrolled masks")

def main() -> IO(Unit):
  do IO<Unit>:
    shifted()
    edges(0n,32,61,57)
    edges(63n,64,129,123)
    edges(64n,128,257,259)
    edges(65n,256,521,517)
    edges(129n,512,1043,844)
    IO.print("PASS clip, shadow, gradient, mask order and partial cells")
