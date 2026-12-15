# Fixed native controls use UniiBot's light theme. Document styles stay independent.
import Base
import ./History.bend as H
import ./Controls.bend as C
import ./Pages.bend as A
import ./Layout.bend as L
import ../reader/Flow.bend as F
import ../../../UniiBots/native/window/Font.bend as Font
import ../../../UniiBots/native/window/Draw.bend as D
import ../../../UniiBots/native/window/Text.bend as T
import ../../../UniiBots/native/window/Web.bend as W
import ../../../UniiBots/native/window/Tokens.bend as K

def box(x: F32, y: F32, w: F32, h: F32, r: F32, c: W.Col, +u: F32, tail: D.Prims) -> D.Prims:
  W.Col{red,green,blue,a} = c
  D.PBox{(x * u : F32),(y * u : F32),(w * u : F32),(h * u : F32),(r * u : F32),red,green,blue,a,tail}

def gradient(a: W.Col, b: W.Col, width: F32, +h: F32, tail: D.Prims) -> D.Prims:
  W.Col{+r,+g,+blue,alpha} = a
  W.Col{r1,g1,b1,a1} = b
  D.PGrd{0.0,0.0,width,h,0.0,r,g,blue,((r1 - r) / h : F32),((g1 - g) / h : F32),((b1 - blue) / h : F32),tail}

def symbol(id: U32) -> T.Strokes:
  match id:
    case 1:
      T.KLine{20.0,12.0,4.0,12.0,T.KLine{4.0,12.0,11.0,5.0,T.KLine{4.0,12.0,11.0,19.0,T.KNil{}}}}
    case 2:
      T.KLine{4.0,12.0,20.0,12.0,T.KLine{20.0,12.0,13.0,5.0,T.KLine{20.0,12.0,13.0,19.0,T.KNil{}}}}
    case 3:
      T.KLine{2.5,11.0,12.0,3.0,T.KLine{12.0,3.0,21.5,11.0,T.KLine{5.0,9.0,5.0,20.0,
        T.KLine{5.0,20.0,19.0,20.0,T.KLine{19.0,20.0,19.0,9.0,T.KLine{12.0,20.0,12.0,14.0,T.KNil{}}}}}}}
    case _:
      T.KRing{5.0,2.0,14.0,20.0,2.0,T.KLine{9.0,8.0,15.0,8.0,T.KLine{9.0,12.0,15.0,12.0,
        T.KLine{9.0,16.0,13.0,16.0,T.KNil{}}}}}

def icon(id: U32, x: F32, +u: F32, colour: W.Col, tail: D.Prims) -> D.Prims:
  W.Col{r,g,b,a} = colour
  T.Icon.draw(symbol(id),(20.0 * u : F32),(x * u : F32),(16.0 * u : F32),r,g,b,a,tail)

def button(+id: U32, +x: F32, m: C.Model, +u: F32, +tail: D.Prims) -> D.Prims:
  C.Model{hist,hot,held,q} = m
  +enabled = C.enabled(id,hist)
  ink = Bool.pick(W.Col,enabled,K.K.text(False{}),W.Col{0.0,0.0,0.0,0.27})
  tone = Bool.pick(W.Col,U32.is_eq(held,id),K.K.sel(False{}),K.K.hot(False{}))
  filled = box(x,8.0,36.0,36.0,10.0,tone,u,tail)
  icon(id,(x + 8.0 : F32),u,ink,Bool.pick(D.Prims,enabled && U32.is_eq(hot,id),filled,tail))

def draw(+m: C.Model, fs: F.Fonts, +width: U32, +u: F32, tail: D.Prims) -> D.Prims:
  F.Fonts{Font.Face{asc,desc,gs},bold} = fs
  +w = U32.to_f32(width)
  bg = gradient(K.K.bg0(False{}),K.K.bg1(False{}),w,(U32.to_f32(L.bar()) * u : F32),tail)
  field = box(136.0,8.0,(w / u - 148.0 : F32),36.0,12.0,W.Col{1.0,1.0,1.0,0.74},u,bg)
  doc = icon(4,148.0,u,K.K.dim(False{}),field)
  label = "Local   /   " ++ A.file(H.route(C.history(m)))
  text = T.Text.run(label,gs,(14.0 * u : F32),(177.0 * u : F32),(31.0 * u : F32),
    0.0,0.0,0.0,0.8,(w - 22.0 * u : F32),(10.0 * u : F32),doc)
  button(1,10.0,m,u,button(2,50.0,m,u,button(3,90.0,m,u,text)))
