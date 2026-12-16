# Compare every visible pixel of address edits against whole-page redraws.
import Base
import ./Browser.bend as B
import ./BrowseCheck.bend as Test
import ./Events.bend as E
import ./View.bend as V
import ./ImageCheck.bend as I
import ./Field.bend as Field
import ../reader/Flow.bend as F
import ../reader/Paint.bend as R
import ../redraw/Check.bend as Q
import ../redraw/Bench.bend as Bench

def edit(s: B.State, text: String, error: String) -> B.State:
  B.State{Test.page(s),B.Editing{Field.select(text),error},False{}}

def compare(+a: B.State, +b: B.State, +fs: F.Fonts, +u: U32, +w: U32, +h: U32) -> IO(Unit):
  +old = Test.pixels(V.draw(a,fs,u,w,h,False{},[]))
  +got = Test.pixels(V.edit(a,old,b,fs,u,w,h,[]))
  +ref = Test.pixels(V.draw(b,fs,u,w,h,True{},[]))
  do IO<Unit>:
    Q.assert(V.same_body(a,b) && Bool.not(V.same(a,b)),"expected an address-only change")
    Q.assert(U32.is_zero(Q.diff(6n+R.depth(w,h),ref,got,0,0,w,h)),"edit differs from full redraw")

def long(n: Nat) -> String:
  match n:
    case 0n: ""
    case 1n+m: "www.example.net/" ++ long(m)

# The old frame can be discarded below the bar without losing image
# pixels, including the split tiles at 1x and in a narrow viewport.
def scroll(prev: V.Frame, +s: B.State, +fs: F.Fonts, +u: U32, +w: U32, +h: U32) -> IO(Unit):
  V.Frame{img,runs} = prev
  got = Test.pixels(V.redraw(True{},img,s,fs,u,w,h,True{},runs))
  ref = Test.pixels(V.draw(s,fs,u,w,h,False{},[]))
  Q.assert(U32.is_zero(Q.diff(6n+R.depth(w,h),got,ref,0,0,w,h)),"toolbar reuse differs from full redraw")

def photos(+cfg: B.Config, +fs: F.Fonts, +u: U32, +w: U32, +h: U32) -> IO(Unit):
  +page = I.open(I.sample(),cfg)
  +loaded = I.inject(page,I.ready(I.slots(page)))
  +url : String = "https://httpbin.org/"
  do IO<Unit>:
    Q.assert(Bool.not(V.same_body(page,edit(loaded,url,"")) || V.same_body(edit(loaded,url,""),edit(page,url,""))),"stale image or focus")
    +moved : B.State <- B.control(Test.page(loaded),Scroll{240.0,300.0,0.0,(0.0 - 48.0 : F32)},cfg,False{})
    Q.assert(V.same_bar(loaded,moved) && V.reuse(loaded,moved) && Bool.not(V.same(loaded,moved)),"expected a reusable toolbar after scroll")
    scroll(V.draw(loaded,fs,u,w,h,True{},[]),moved,fs,u,w,h)
    +sel : B.State <- IO.pure(B.State,edit(loaded,url,""))
    Q.assert(Bool.not(V.same_body(sel,edit(moved,url,""))),"stale scroll position")
    compare(sel,E.type_text("b",sel),fs,u,w,h)
    compare(sel,E.type_text("áéíç",sel),fs,u,w,h)

# Feed the returned tree into the next edit. A stale edge can survive
# several updates even when isolated edits from a fresh frame look right.
def typing(text: String, +s: B.State, frame: V.Frame, +fs: F.Fonts, +u: U32, +w: U32, +h: U32) -> IO(Unit):
  match text frame:
    case SNil{} _: IO.pure(Unit,Unit{})
    case SCon{ch,tail} V.Frame{old,runs}:
      +next = E.type_text(SCon{ch,""},s)
      +got = V.edit(s,old,next,fs,u,w,h,runs)
      ref = Test.pixels(V.draw(next,fs,u,w,h,True{},[]))
      do IO<Unit>:
        Q.assert(U32.is_zero(Q.diff(6n+R.depth(w,h),ref,Test.pixels(got),0,0,w,h)),"stale pixels while typing")
        typing(tail,next,got,fs,u,w,h)

def home(+cfg: B.Config, +fs: F.Fonts, +u: U32, +w: U32, +h: U32) -> IO(Unit):
  +s = B.initial(cfg)
  +error = edit(s,"invalid","Invalid address")
  do IO<Unit>:
    Q.assert(Bool.not(V.same_body(error,E.type_text("a",error))),"stale error banner")
    typing("https://www.exemplo.com/página?q=ação&item=Wi_17",s,V.draw(s,fs,u,w,h,False{},[]),fs,u,w,h)
    +a : B.State <- IO.pure(B.State,E.type_text("a",s))
    compare(s,a,fs,u,w,h)
    compare(a,s,fs,u,w,h)
    +paste : B.State <- IO.pure(B.State,E.type_text(long(17n),s))
    compare(a,paste,fs,u,w,h)
    +sized : B.State <- IO.pure(B.State,E.type_text("https://exemplo.com/página?q=áéíóú",s))
    compare(sized,a,fs,u,w,h)
    compare(sized,s,fs,u,w,h)
    compare(a,sized,fs,u,w,h)
    compare(paste,a,fs,u,w,h)
    compare(paste,s,fs,u,w,h)
    compare(E.type_text("WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW",s),a,fs,u,w,h)
    compare(sized,E.type_text("w",sized),fs,u,w,h)
    compare(E.type_text("w",sized),sized,fs,u,w,h)
    compare(E.type_text("https://exemplo.com/página?q=abc",s),sized,fs,u,w,h)
    left : B.State <- E.event(Key{63234,True{}},paste,cfg)
    compare(paste,left,fs,u,w,h)

def run(+fs: F.Fonts, +u: U32, +width: U32, +height: U32) -> IO(Unit):
  +cfg : B.Config = B.Config{"build/web/Rede",fs,width,(height - 52 : U32),u}
  +w = (width * u : U32)
  +h = (height * u : U32)
  do IO<Unit>:
    home(cfg,fs,u,w,h)
    photos(cfg,fs,u,w,h)

# Rendering a growing address must leave fewer image leaves than a
# full redraw, while preserving the colour of every physical pixel.
def smaller(last: V.Frame, ref: V.Frame) -> IO(Unit):
  V.Frame{+a,i} = last
  V.Frame{+b,j} = ref
  +before = Bench.leaves(b)
  +after = Bench.leaves(a)
  do IO<Unit>:
    Q.assert(U32.is_zero(Q.diff(11n,a,b,0,0,1600,1120)),"typed pixels changed")
    IO.print("frame leaves " ++ U32.show(before) ++ " -> " ++ U32.show(after))
    Q.assert((after < before : U32),"expected a smaller address tree")

# An edit inherits all page tiles outside the field. Compare leaf counts
# against the same renderer that produced them, then also check every
# pixel against the other renderer. Run both directions.
def repeat_key(n: Nat, +s: B.State, frame: V.Frame, +fs: F.Fonts, +fast: Bool) -> IO(Unit):
  match n frame:
    case 0n +last:
      other = Test.pixels(V.draw(s,fs,2,1600,1120,Bool.not(fast),[]))
      do IO<Unit>:
        Q.assert(U32.is_zero(Q.diff(11n,Test.pixels(last),other,0,0,1600,1120)),"cross-renderer edit")
        smaller(last,V.draw(s,fs,2,1600,1120,fast,[]))
    case 1n+m V.Frame{old,runs}:
      +next = E.type_text("a",s)
      repeat_key(m,next,V.edit(s,old,next,fs,2,1600,1120,runs),fs,fast)

def main() -> IO(Unit):
  do IO<Unit>:
    +fs : F.Fonts <- F.prepared("build/reader/")
    +start : B.State = B.initial(B.Config{"build/web/Rede",fs,800,508,2})
    repeat_key(37n,start,V.draw(start,fs,2,1600,1120,False{},[]),fs,False{})
    repeat_key(37n,start,V.draw(start,fs,2,1600,1120,True{},[]),fs,True{})
    run(fs,1,800,560)
    run(fs,2,800,560)
    run(fs,1,381,297)
    run(fs,2,381,297)
    IO.print("PASS scrolling and edits at 1x and 2x, narrow windows, continuous typing, selection, long paste, caret and invalidation")
