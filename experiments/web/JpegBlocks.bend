# Keep both separable IDCT passes in Gralha's original F32 order. A row
# holds eight scalar values instead of walking a linked list per product.
import Base
import gralha-jpeg-decode@0.1.0.1/jpeg.bend as J
import gralha-bytes@0.1.0.1/bytes.bend as B

type Row is Data:
  Row{a: F32, b: F32, c: F32, d: F32, e: F32, f: F32, g: F32, h: F32}

type Block is Data:
  Block{a: Row, b: Row, c: Row, d: Row, e: Row, f: Row, g: Row, h: Row}

def weights(+x: U32) -> Row:
  Row{J.jpeg.idct.basis(x,0),J.jpeg.idct.basis(x,1),J.jpeg.idct.basis(x,2),J.jpeg.idct.basis(x,3),
    J.jpeg.idct.basis(x,4),J.jpeg.idct.basis(x,5),J.jpeg.idct.basis(x,6),J.jpeg.idct.basis(x,7)}

def basis() -> Block:
  Block{weights(0),weights(1),weights(2),weights(3),weights(4),weights(5),weights(6),weights(7)}

def dot(row: Row, basis: Row) -> F32:
  Row{a,b,c,d,e,f,g,h} = row
  Row{p,q,r,s,t,u,v,w} = basis
  (0.0 + a*p + b*q + c*r + d*s + e*t + f*u + g*v + h*w : F32)

def transform(+row: Row, table: Block) -> Row:
  Block{a,b,c,d,e,f,g,h} = table
  Row{dot(row,a),dot(row,b),dot(row,c),dot(row,d),dot(row,e),dot(row,f),dot(row,g),dot(row,h)}

def transpose(b: Block) -> Block:
  Block{Row{a0,a1,a2,a3,a4,a5,a6,a7},Row{b0,b1,b2,b3,b4,b5,b6,b7},
    Row{c0,c1,c2,c3,c4,c5,c6,c7},Row{d0,d1,d2,d3,d4,d5,d6,d7},
    Row{e0,e1,e2,e3,e4,e5,e6,e7},Row{f0,f1,f2,f3,f4,f5,f6,f7},
    Row{g0,g1,g2,g3,g4,g5,g6,g7},Row{h0,h1,h2,h3,h4,h5,h6,h7}} = b
  Block{Row{a0,b0,c0,d0,e0,f0,g0,h0},Row{a1,b1,c1,d1,e1,f1,g1,h1},
    Row{a2,b2,c2,d2,e2,f2,g2,h2},Row{a3,b3,c3,d3,e3,f3,g3,h3},
    Row{a4,b4,c4,d4,e4,f4,g4,h4},Row{a5,b5,c5,d5,e5,f5,g5,h5},
    Row{a6,b6,c6,d6,e6,f6,g6,h6},Row{a7,b7,c7,d7,e7,f7,g7,h7}}

def pass(rows: Block, +table: Block) -> Block:
  Block{a,b,c,d,e,f,g,h} = rows
  transpose(Block{transform(a,table),transform(b,table),transform(c,table),transform(d,table),
    transform(e,table),transform(f,table),transform(g,table),transform(h,table)})

def value(src: B.Bytes, q: B.Bytes, off: U32, +i: U32) -> F32:
  (J.jpeg.signed(B.bytes.get(src,(off + i : U32))) * U32.to_f32(B.bytes.get(q,i)) : F32)

def row(+src: B.Bytes, +q: B.Bytes, +off: U32, +i: U32) -> Row:
  Row{value(src,q,off,i),value(src,q,off,(i + 1 : U32)),value(src,q,off,(i + 2 : U32)),
    value(src,q,off,(i + 3 : U32)),value(src,q,off,(i + 4 : U32)),value(src,q,off,(i + 5 : U32)),
    value(src,q,off,(i + 6 : U32)),value(src,q,off,(i + 7 : U32))}

def unpack(+src: B.Bytes, +q: B.Bytes, +off: U32) -> Block:
  Block{row(src,q,off,0),row(src,q,off,8),row(src,q,off,16),row(src,q,off,24),
    row(src,q,off,32),row(src,q,off,40),row(src,q,off,48),row(src,q,off,56)}

def byte(v: F32) -> U32:
  F32.to_u32(F32.clamp(F32.floor((v + 128.5 : F32)),0.0,255.0))

# A row always starts on an eight-sample boundary in a padded plane.
# Store it with one tree update, using Gralha's packed little-endian leaves.
def word(a: F32, b: F32, c: F32, d: F32) -> B.ByteTree:
  B.ByteWord{(byte(a) + byte(b)*256 + byte(c)*65536 + byte(d)*16777216 : U32)}

def split(t: B.ByteTree) -> B.ByteTree:
  match t:
    case B.ByteFlat{+v}: B.ByteNode{B.ByteFlat{v},B.ByteFlat{v}}
    case other: other

def put(n: Nat, t: B.ByteTree, +i: U32, +cap: U32, row: B.ByteTree) -> B.ByteTree:
  match n t:
    case 0n _: row
    case 1n+m B.ByteNode{+l,+r}:
      +half = (cap / 2 : U32)
      +left = (i < half : U32)
      child = split(Bool.pick(B.ByteTree,left,l,r))
      +xs = put(m,child,(i % half : U32),half,row)
      Bool.pick(B.ByteTree,left,B.ByteNode{xs,r},B.ByteNode{l,xs})
    case _ other: other

def store(r: Row, i: U32, out: B.Bytes) -> B.Bytes:
  Row{a,b,c,d,e,f,g,h} = r
  B.Bytes{xs,n,+cap} = out
  data : B.ByteTree = B.ByteNode{word(a,b,c,d),word(e,f,g,h)}
  B.Bytes{put(B.bytes.depth(cap,8,0n),split(xs),i,cap,data),n,cap}

def write(rows: Block, +i: U32, +stride: U32, out: B.Bytes) -> B.Bytes:
  Block{a,b,c,d,e,f,g,h} = rows
  p = store(a,i,out)
  q = store(b,(i + stride : U32),p)
  r = store(c,(i + 2*stride : U32),q)
  s = store(d,(i + 3*stride : U32),r)
  t = store(e,(i + 4*stride : U32),s)
  u = store(f,(i + 5*stride : U32),t)
  v = store(g,(i + 6*stride : U32),u)
  store(h,(i + 7*stride : U32),v)

def blocks(n: Nat, +i: U32, +cols: U32, +src: B.Bytes, +q: B.Bytes, +table: Block, out: B.Bytes) -> B.Bytes:
  match n:
    case 0n: out
    case 1n+m:
      data = unpack(src,q,(i * 64 : U32))
      pixels = pass(pass(data,table),table)
      start = (i / cols * cols * 64 + i % cols * 8 : U32)
      blocks(m,(i + 1 : U32),cols,src,q,table,write(pixels,start,(cols * 8 : U32),out))

def planes(xs: List<&2,J.JPEGComponent>, +qs: List<&2,J.JPEGQuant>, +table: Block) -> List<&2,J.JPEGComponent>:
  match xs:
    case Nil{}: []
    case J.JPEGComponent{id,h,v,+q,dc,ac,p,+w,+rows,+src,old} <> tail:
      +n = (w * rows : U32)
      samples = blocks(U32.to_nat(n),0,w,src,J.jpeg.quant.find(qs,q),table,B.bytes.zero((n * 64 : U32)))
      J.JPEGComponent{id,h,v,q,dc,ac,p,w,rows,src,samples} <> planes(tail,qs,table)

def components(xs: List<&2,J.JPEGComponent>, qs: List<&2,J.JPEGQuant>) -> List<&2,J.JPEGComponent>:
  planes(xs,qs,basis())
