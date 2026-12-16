import Base
import ./Cascade.bend as C
import ./Declarations.bend as D
import ./Values.bend as V
import ./Style.bend as S
import ../redraw/Check.bend as Q

def check(s: S.Style) -> Bool:
  S.Style{fg,bg,size,line,w,a,u,h,t,r,b,l,i,j,k,o,x,y} = s
  U32.is_eq(fg,1122867) && U32.is_eq(bg,16711680) && U32.is_eq(size,24)
    && U32.is_eq(line,5000150) && U32.is_eq(w,1) && U32.is_eq(a,1)
    && U32.is_eq(t,800) && U32.is_eq(r,1000200) && U32.is_eq(b,600) && U32.is_zero(l)

def roundtrip(s: Maybe<&2,S.Style>) -> Bool:
  match s:
    case Some{v}: check(v)
    case _: False{}

def links() -> IO(Unit):
  +rules = C.parse("a:link{color:red} a{color:blue} a:visited{color:green!important} .note :any-link{text-decoration:none}")
  +to : C.Node = C.Node{"a","",[],True{}}
  +plain : C.Node = C.Node{"a","",[],False{}}
  note : C.Node = C.Node{"td","",["note"],False{}}
  do IO<Unit>:
    Q.assert(U32.is_eq(C.get(C.collect(rules,[to]),"color",0),16711680),"link specificity")
    Q.assert(U32.is_eq(C.get(C.collect(rules,[plain]),"color",0),255),"anchor without href")
    Q.assert(U32.is_zero(C.get(C.collect(rules,[to,note]),"text-decoration",1)),"descendant link")
    Q.assert(U32.is_eq(V.length("12pt"),1600) && U32.is_eq(V.length("8.5pt"),1133)
      && U32.is_eq(V.length("8000pt"),V.invalid()),"CSS points")

def colors() -> IO(Unit):
  do IO<Unit>:
    Q.assert(U32.is_eq(V.solid("red"),16711680) && U32.is_eq(V.solid("rebeccapurple"),6697881)
      && U32.is_eq(V.solid("transparent"),V.clear()),"named color")
    Q.assert(U32.is_eq(V.solid("rgb(1, 2, 3)"),66051) && U32.is_eq(V.solid("#abc"),11189196),"rgb and hex")
    Q.assert(U32.is_eq(V.solid("rgba(1,2,3,1)"),V.invalid()) && U32.is_eq(V.solid("rgb(1,2,3"),V.invalid())
      && U32.is_eq(V.solid("rgb(1,256,3)"),V.invalid()) && U32.is_eq(V.solid("redd"),V.invalid()),"invalid color")
    +props : List<&2,D.Prop> = D.parse("margin-right:2px!important;grid-template-column:bad;background-color:rebeccapurple")
    Q.assert(U32.is_eq(C.get(props,"margin-right",0),200)
      && U32.is_eq(C.get(props,"background-color",0),6697881),"longhand after shorthand prefix")

def main() -> IO(Unit):
  +rules = C.parse("/* p{color:yellow} */ body{font-size:20px;text-align:center}"
    ++ "p{color:red} .card{color:green!important} #feature{color:#123!important} p.card{font-size:120%}"
    ++ "main .card{line-height:1.5; font-weight:bold} aside .card{display:none}"
    ++ "p,h1{margin:8px 2em 6px 0} p{background:blue} p{background:rgb(255, 0, 0)}"
    ++ "@media print{p{display:none!important}} p:hover{color:red!important}")
  +body : C.Node = C.Node{"body","",[],False{}}
  +p : C.Node = C.Node{"p","feature",["a","card"],False{}}
  +parent = S.compute("body",C.collect(rules,[body]),S.initial())
  props = C.collect(rules,[p,C.Node{"main","",[],False{}},body])
  +test = S.compute("p",List.append(&2,D.Prop,D.parse("color:black;font-size:oops"),props),parent)
  +hidden = S.compute("p",C.collect(rules,[p,C.Node{"aside","",[],False{}},body]),parent)
  do IO<Unit>:
    links()
    colors()
    Q.assert(check(test) && Bool.not(S.hidden(test)),S.show(test))
    Q.assert(S.hidden(hidden),"descendant selector")
    Q.assert(roundtrip(S.read(S.show(test))),"computed style encoding")
    Q.assert(U32.is_eq(V.color("#11aaff"),1157887) && U32.is_eq(V.color("#ggg"),V.invalid()),"hex")
    Q.assert(U32.is_eq(V.pixels(V.length("2.5rem"),12,500,300),40) && U32.is_eq(V.pixels(V.length("10%"),12,500,300),50),"lengths")
    Q.assert(U32.is_eq(C.get(D.parse("color:red;color:blue;color:bad"),"color",0),255),"order and invalid values")
    IO.print("PASS selectors, specificity, source order, inheritance, important, hidden, colors, lengths and encoding")
