# Each branch reads its parent list once. Build the tail first so overlapping
# blocks and shapes keep their original front-to-back order in every child.
import Base
import ../../../UniiBots/native/window/Draw.bend as D

type Lists is Data:
  Lists{tl: D.Prims, tr: D.Prims, bl: D.Prims, br: D.Prims}

def block(rest: Lists, +left: Bool, +right: Bool, +top: Bool, +bottom: Bool, +x: U32, +y: U32,
  +a: U32, +b: U32, +c: U32, +d: U32, +r: F32, +g: F32, +blue: F32, +alpha: F32) -> Lists:
  Lists{tl,tr,bl,br} = rest
  Lists{D.Prims.blk(left && top,x,y,a,b,c,d,r,g,blue,alpha,tl),
    D.Prims.blk(right && top,x,y,a,b,c,d,r,g,blue,alpha,tr),
    D.Prims.blk(left && bottom,x,y,a,b,c,d,r,g,blue,alpha,bl),
    D.Prims.blk(right && bottom,x,y,a,b,c,d,r,g,blue,alpha,br)}

# Bin.rect filters a single non-glyph shape. Splice that result onto the
# filtered tail, closing clips against the real tail to drop empty pairs.
def prepend(one: D.Prims, rest: D.Prims) -> D.Prims:
  match one:
    case D.PEnd{x,y,w,h,r,n}:
      D.Clip.close(rest,x,y,w,h,r)
    case D.PBox{x,y,w,h,rad,r,g,b,a,n}:
      D.PBox{x,y,w,h,rad,r,g,b,a,rest}
    case D.PShd{x,y,w,h,rad,z,r,g,b,a,n}:
      D.PShd{x,y,w,h,rad,z,r,g,b,a,rest}
    case D.PGrd{x,y,w,h,rad,r,g,b,dr,dg,db,n}:
      D.PGrd{x,y,w,h,rad,r,g,b,dr,dg,db,rest}
    case D.PBeg{x,y,w,h,rad,n}:
      D.PBeg{x,y,w,h,rad,rest}
    case D.PBlk{x,y,a,b,c,d,r,g,blue,alpha,n}:
      D.PBlk{x,y,a,b,c,d,r,g,blue,alpha,rest}
    case D.PNil{}:
      rest

def shape(rest: Lists, +one: D.Prims, +x: U32, +y: U32, +s: U32) -> Lists:
  Lists{tl,tr,bl,br} = rest
  +right = (x + s : U32)
  +bottom = (y + s : U32)
  Lists{prepend(D.Bin.rect(one,x,y,s),tl),prepend(D.Bin.rect(one,right,y,s),tr),
    prepend(D.Bin.rect(one,x,bottom,s),bl),prepend(D.Bin.rect(one,right,bottom,s),br)}

def partition(ps: D.Prims, +x: U32, +y: U32, +s: U32) -> Lists:
  match ps:
    case D.PNil{}:
      Lists{D.PNil{},D.PNil{},D.PNil{},D.PNil{}}
    case D.PBlk{+bx,+by,a,b,c,d,r,g,blue,alpha,n}:
      # Biased, half-open 4 px spans. A block can touch two or four children.
      +mx = (x + s + 1024 : U32)
      +my = (y + s + 1024 : U32)
      block(partition(n,x,y,s),
        ((bx + 4 > x + 1024) && (bx < mx) : U32),((bx + 4 > mx) && (bx < mx + s) : U32),
        ((by + 4 > y + 1024) && (by < my) : U32),((by + 4 > my) && (by < my + s) : U32),
        bx,by,a,b,c,d,r,g,blue,alpha)
    case D.PBox{u,v,w,h,rad,r,g,b,a,n}:
      shape(partition(n,x,y,s),D.PBox{u,v,w,h,rad,r,g,b,a,D.PNil{}},x,y,s)
    case D.PGrd{u,v,w,h,rad,r,g,b,dr,dg,db,n}:
      shape(partition(n,x,y,s),D.PGrd{u,v,w,h,rad,r,g,b,dr,dg,db,D.PNil{}},x,y,s)
    case D.PShd{u,v,w,h,rad,z,r,g,b,a,n}:
      shape(partition(n,x,y,s),D.PShd{u,v,w,h,rad,z,r,g,b,a,D.PNil{}},x,y,s)
    case D.PBeg{u,v,w,h,rad,n}:
      shape(partition(n,x,y,s),D.PBeg{u,v,w,h,rad,D.PNil{}},x,y,s)
    case D.PEnd{u,v,w,h,rad,n}:
      shape(partition(n,x,y,s),D.PEnd{u,v,w,h,rad,D.PNil{}},x,y,s)

def quadrant(q: Lists, i: U32) -> D.Prims:
  Lists{tl,tr,bl,br} = q
  match i:
    case 0:
      tl
    case 1:
      tr
    case 2:
      bl
    case _:
      br

def node(+k: Nat, off: Bool, c: U32, ps: D.Prims, +x: U32, +y: U32, +w: U32, +h: U32) -> D.Cells:
  match k off c:
    case _ True{} _:
      D.COff{}
    case 0n False{} 0:
      D.CLeaf{ps}
    case 1n+e False{} 0:
      +s = U32.shln(64,e)
      +r = (x + s : U32)
      +b = (y + s : U32)
      +q = partition(ps,x,y,s)
      +nw = quadrant(q,0)
      +ne = quadrant(q,1)
      +sw = quadrant(q,2)
      +se = quadrant(q,3)
      tl tr bl br = node(e,False{},D.Bin.cover(nw,x,y,s),nw,x,y,w,h)
        node(e,D.Bin.off(r,y,w,h),D.Bin.cover(ne,r,y,s),ne,r,y,w,h)
        node(e,D.Bin.off(x,b,w,h),D.Bin.cover(sw,x,b,s),sw,x,b,w,h)
        node(e,D.Bin.off(r,b,w,h),D.Bin.cover(se,r,b,s),se,r,b,w,h)
      D.CQua{tl,tr,bl,br}
    case _ False{} rgb:
      D.CPix{(rgb .&. 16777215 : U32)}

def build(k: Nat, ps: D.Prims, w: U32, h: U32) -> D.Cells:
  node(k,False{},0,ps,0,0,w,h)
