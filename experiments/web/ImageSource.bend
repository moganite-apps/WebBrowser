# Image URLs are resolved against <base>, then checked against the final
# document origin. The network worker repeats this check on every hop.
import Base
import ./Address.bend as A
import ./Html.bend as H
import element-html@0.1.0.2/dom.bend as Dom
import bend-kit-url@0.4.1.0/url.bend as U

type Site is Data:
  Site{origin: U.Abs, base: U.Abs}

def dimension(+s: String) -> U32:
  n = Maybe.default(&2,U32,U32.read(String.trim(String.take(s,10n))),0)
  U32.min(65535,n)

def useful(+attrs: List<&2,Dom.Attr>) -> Bool:
  +w = H.attr(attrs,"width")
  +h = H.attr(attrs,"height")
  Bool.not(H.hidden(attrs) || String.eq(w,"0") || String.eq(h,"0") || (String.eq(w,"1") && String.eq(h,"1")))

def candidate(origin: U.Abs, to: Maybe<&2,U.Abs>) -> String:
  match to:
    case None{}: ""
    case Some{U.Abs{+s,+h,+p,+path}}:
      +url : U.Abs = U.Abs{s,h,p,path}
      +file = String.to_lower(U.abs.fst(U.take_to(path,63)))
      unsupported = String.ends_with(file,".svg") || String.ends_with(file,".gif") || String.ends_with(file,".webp")
        || String.ends_with(file,".avif") || String.ends_with(file,".ico")
      Bool.pick(String,A.same_origin(origin,url) && Bool.not(unsupported),A.show(url),"")

def source(site: Site, +attrs: List<&2,Dom.Attr>) -> String:
  Site{origin,base} = site
  Bool.pick(String,useful(attrs),candidate(origin,A.resolve(base,H.attr(attrs,"src"))),"")

def base(site: Site) -> U.Abs:
  Site{origin,base} = site
  base

def href(to: Maybe<&2,U.Abs>) -> String:
  match to:
    case Some{u}: A.show(u)
    case None{}: ""

def row(r: H.Rows, +attrs: List<&2,Dom.Attr>, url: String, to: String, style: String, back: String) -> H.Rows:
  H.Rows{tag,pieces,xs,n} = r
  +alt = String.take(H.clean(H.attr(attrs,"alt")),160n)
  label = Bool.pick(String,String.is_empty(alt),"Imagem",alt)
  w = U32.show(dimension(H.attr(attrs,"width")))
  h = U32.show(dimension(H.attr(attrs,"height")))
  line = String.join([style,"I",url,w,h,to,label],"\t")
  H.Rows{back,[],line <> xs,(n + 1 : U32)}
