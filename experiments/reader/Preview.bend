import Base
import ./Article.bend as A
import ./Flow.bend as L
import ./Paint.bend as P
import ../../../UniiBots/native/window/Png.bend as PNG

def save(f: P.Frame) -> IO(Unit):
  P.Frame{sheet, y, img} = f
  PNG.Png.save("build/reader/article.png", img, 2048, 1600, 1120)

def main() -> IO(Unit):
  do IO<Unit>:
    words : List<&2, A.Block> <- A.load()
    fs : L.Fonts <- L.fonts()
    t : Nat <- IO.now()
    f : P.Frame <- IO.pure(P.Frame, P.draw(P.fresh(L.page(words, fs, 800), 1600, 2), False{}, 1120, 0))
    now : Nat <- IO.now()
    IO.print("layout_paint_ms=" ++ Nat.show(Nat.sub(now, t)))
    save(f)
