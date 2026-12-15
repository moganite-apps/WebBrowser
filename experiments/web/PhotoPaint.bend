# Blit already decoded tiles in physical window coordinates. Y coordinates
# include the scroll offset to avoid unsigned subtraction above the viewport.
import Base
import ./Gallery.bend as G
import ./Photo.bend as T
import ./WebLayout.bend as W
import ../navigation/Layout.bend as L

import ./Blit.bend as Blit

def draw(hit: Maybe<&2,G.Entry>, img: Image, x: U32, y: U32, +shift: U32, +u: U32, size: U32, w: U32, h: U32, clip: U32) -> Image:
  match hit:
    case Some{G.Entry{T.Asset{url,iw,ih,bg},Some{Blit.Bitmap{src,px,py}}}}:
      +left = (x * u : U32)
      +top = ((L.bar() + y) * u : U32)
      source = (512 * u : U32)
      b : Blit.Bounds = Blit.Bounds{left,top,U32.min(w,(left + iw * u : U32)),U32.min((h + shift : U32),(top + ih * u : U32)),clip,source,src,(px * u : U32),(py * u : U32)}
      Blit.paint(16n,2,Blit.quadrants(img),b,0,shift,size)
    case _: img

def render(xs: List<&2,T.Slot>, +cache: List<&2,G.Entry>, img: Image, +shift: U32, +u: U32, +size: U32, +w: U32, +h: U32, +clip: U32) -> Image:
  match xs:
    case Nil{}: img
    case T.Slot{k,x,y} <> rest:
      frame = draw(G.lookup(cache,k),img,x,y,shift,u,size,w,h,clip)
      render(rest,cache,frame,shift,u,size,w,h,clip)

def overlay(paper: W.Paper, img: Image, +top: U32, vh: U32, +u: U32, depth: Nat, w: U32, h: U32, note: Bool) -> Image:
  match paper:
    case W.Paper{doc,c,G.State{Nil{},j,v}}: img
    case W.Paper{doc,c,G.State{cache,j,v}}:
      clip = ((top + Bool.pick(U32,note,98,L.bar())) * u : U32)
      render(G.visible(W.slots(c),top,(top + vh : U32)),cache,img,(top * u : U32),u,U32.shln(1,depth),w,h,clip)
