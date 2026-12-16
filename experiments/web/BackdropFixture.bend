# Isolate the colors of the IANA capture after style computation.
# Keep style IDs, layout, document text and link destinations intact.
import Base

def original(+c: String) -> String:
  Bool.pick(String,String.eq(c,"5658191"),"0",Bool.pick(String,String.eq(c,"3046858"),"238",c))

def style(values: List<&2,String>, ink: Bool, paper: Bool) -> String:
  match values:
    case +fg <> bg <> tail:
      text = Bool.pick(String,ink,fg,original(fg))
      fill = Bool.pick(String,paper,bg,"16777215")
      String.join(text <> fill <> tail,",")
    case bad: String.join(bad,",")

def row(line: String, ink: Bool, paper: Bool) -> String:
  match line:
    case SCon{'D',SCon{'\t',s}}: "D\t" ++ style(String.split(s,','),ink,paper)
    case SCon{'W',SCon{'\t',SCon{'0',SCon{'\t',s}}}}: "W\t0\t" ++ style(String.split(s,','),ink,paper)
    case other: other

def rows(xs: List<&2,String>, +ink: Bool, +paper: Bool) -> List<&2,String>:
  match xs:
    case Nil{}: []
    case s <> rest: row(s,ink,paper) <> rows(rest,ink,paper)

def emit(s: String, ink: Bool, paper: Bool) -> IO(Unit):
  IO.print(String.join(rows(String.lines(String.trim(s)),ink,paper),"\n"))

def run(args: List<String>, s: String) -> IO(Unit):
  match args:
    case _ <> "flat" <> Nil{}: emit(s,False{},False{})
    case _ <> "ink" <> Nil{}: emit(s,True{},False{})
    case _ <> "paper" <> Nil{}: emit(s,False{},True{})
    case _ <> "theme" <> Nil{}: emit(s,True{},True{})
    case _: IO.die(Unit,1,"Choose flat, ink, paper or theme")

def input(args: List<String>, pair: File & Result<&1,&1,U32 & String,String>) -> IO(Unit):
  (file,result) = pair
  do IO<Unit>:
    File.close(file)
    data : String <- IO.pass(String,result)
    run(args,data)

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    file : File <- IO.try(File,File.open("/dev/stdin","r"))
    pair : File & Result<&1,&1,U32 & String,String> <- File.read(file,524288)
    input(args,pair)
