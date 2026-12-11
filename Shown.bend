import Base
import ../bend-wire/Wire.bend as W

# Shown: a column whose type is a Haskell data type kept by persistent's
# derivePersistField: the text Haskell's `show` writes of its value, as
# `ReactionI 3 22 1 1`, `PostAmbitI (Just 3) Nothing (Just 5) 2` and
# `SystemNotificationI "a \"quoted\" word"`.
#
# What it means. `hs.read(text)` is the value the text shows (`hs.V`): a
# constructor with its arguments, a whole number, or a string (its escapes
# read: \" \\ \n \t ..., a code point's decimal, a control character's
# name, \& for nothing); None for what `show` does not write of such a
# type (records, lists and tuples are not read). To write one, a statement
# joins the constructor's name and its arguments' texts; a string argument
# is shown by bend-json's `ae.show.s`.
#
# Every def is prefixed `hs.` (a program's defs share one namespace).

type hs.V is Data:
  hs.C{name: String, args: List<&2, hs.V>}
  hs.I{digits: String}
  hs.S{s: String}

type hs.Tok is Data:
  hs.TOpen{}
  hs.TClose{}
  hs.TId{s: String}
  hs.TInt{s: String}
  hs.TStr{s: String}

def hs.digit(+c: U32) -> Bool:
  Bool.not(U32.is_lt(c, 48)) && U32.is_lt(c, 58)

def hs.idc(+c: U32) -> Bool:
  hs.digit(c) || (Bool.not(U32.is_lt(c, 65)) && U32.is_lt(c, 91)) || (Bool.not(U32.is_lt(c, 97)) && U32.is_lt(c, 123)) || U32.is_eq(c, 95) || U32.is_eq(c, 39)

# the characters at the head of a text that `p` holds of, and the rest
def hs.span.cons(+c: U32, r: String & String) -> String & String:
  match r:
    case (a, b):
      (SCon{Chr{c}, a}, b)

def hs.span.at(ok: Bool, +c: U32, +t: String, more: Unit -> String & String) -> String & String:
  match ok:
    case False{}:
      ("", SCon{Chr{c}, t})
    case True{}:
      hs.span.cons(c, more(Unit{}))

def hs.digits(s: String) -> String & String:
  match s:
    case SNil{}:
      ("", "")
    case SCon{Chr{+c}, +t}:
      hs.span.at(hs.digit(c), c, t, u => hs.digits(t))

def hs.ident(s: String) -> String & String:
  match s:
    case SNil{}:
      ("", "")
    case SCon{Chr{+c}, +t}:
      hs.span.at(hs.idc(c), c, t, u => hs.ident(t))

# the control characters' names, by code (show's own, and SP and DEL)
def hs.names() -> List<&2, W.wr.H>:
  [ W.wr.H{"NUL", "0"}, W.wr.H{"SOH", "1"}, W.wr.H{"STX", "2"}, W.wr.H{"ETX", "3"}, W.wr.H{"EOT", "4"}, W.wr.H{"ENQ", "5"}, W.wr.H{"ACK", "6"}, W.wr.H{"BEL", "7"}
  , W.wr.H{"DLE", "16"}, W.wr.H{"DC1", "17"}, W.wr.H{"DC2", "18"}, W.wr.H{"DC3", "19"}, W.wr.H{"DC4", "20"}, W.wr.H{"NAK", "21"}, W.wr.H{"SYN", "22"}, W.wr.H{"ETB", "23"}
  , W.wr.H{"CAN", "24"}, W.wr.H{"SUB", "26"}, W.wr.H{"ESC", "27"}, W.wr.H{"DEL", "127"}
  , W.wr.H{"BS", "8"}, W.wr.H{"HT", "9"}, W.wr.H{"LF", "10"}, W.wr.H{"VT", "11"}, W.wr.H{"FF", "12"}, W.wr.H{"CR", "13"}, W.wr.H{"SO", "14"}, W.wr.H{"SI", "15"}
  , W.wr.H{"EM", "25"}, W.wr.H{"FS", "28"}, W.wr.H{"GS", "29"}, W.wr.H{"RS", "30"}, W.wr.H{"US", "31"}, W.wr.H{"SP", "32"} ]

# what an escape (the text after its backslash) stands for: a character
# or nothing (\&), and the rest
type hs.Esc is Data:
  hs.Esc{char: Maybe<&2, U32>, rest: String}

# the name a text starts with (the three-letter ones first, so \SOH is not
# \SO then H): its code, and the rest
def hs.named(ns: List<&2, W.wr.H>, +s: String) -> Maybe<&2, hs.Esc>:
  match ns:
    case Nil{}:
      None{}
    case Con{W.wr.H{+n, +code}, t}:
      W.wr.if(Maybe<&2, hs.Esc>, String.starts_with(s, n), u => Some{hs.Esc{U32.read(code), String.drop(s, String.length(n))}}, u => hs.named(t, s))

def hs.simple(+c: U32) -> Maybe<&2, U32>:
  Bool.pick(Maybe<&2, U32>, U32.is_eq(c, 34) || U32.is_eq(c, 92) || U32.is_eq(c, 39), Some{c},
  Bool.pick(Maybe<&2, U32>, U32.is_eq(c, 97), Some{7},
  Bool.pick(Maybe<&2, U32>, U32.is_eq(c, 98), Some{8},
  Bool.pick(Maybe<&2, U32>, U32.is_eq(c, 102), Some{12},
  Bool.pick(Maybe<&2, U32>, U32.is_eq(c, 110), Some{10},
  Bool.pick(Maybe<&2, U32>, U32.is_eq(c, 114), Some{13},
  Bool.pick(Maybe<&2, U32>, U32.is_eq(c, 116), Some{9},
  Bool.pick(Maybe<&2, U32>, U32.is_eq(c, 118), Some{11}, None{}))))))))

def hs.esc.num(r: String & String) -> Maybe<&2, hs.Esc>:
  match r:
    case (ds, rest):
      Some{hs.Esc{U32.read(ds), rest}}

def hs.esc.simple(m: Maybe<&2, U32>, +c: U32, +t: String) -> Maybe<&2, hs.Esc>:
  match m:
    case Some{x}:
      Some{hs.Esc{Some{x}, t}}
    case None{}:
      hs.named(hs.names(), SCon{Chr{c}, t})

def hs.esc(s: String) -> Maybe<&2, hs.Esc>:
  match s:
    case SNil{}:
      None{}
    case SCon{Chr{+c}, +t}:
      W.wr.if(Maybe<&2, hs.Esc>, U32.is_eq(c, 38), u => Some{hs.Esc{None{}, t}}, u =>
      W.wr.if(Maybe<&2, hs.Esc>, hs.digit(c), u => hs.esc.num(hs.digits(SCon{Chr{c}, t})), u =>
        hs.esc.simple(hs.simple(c), c, t)))

def hs.str.put(m: Maybe<&2, U32>, r: Maybe<&2, W.wr.Two>) -> Maybe<&2, W.wr.Two>:
  match m r:
    case x None{}:
      None{}
    case None{} Some{p}:
      Some{p}
    case Some{c} Some{W.wr.Two{a, b}}:
      Some{W.wr.Two{SCon{Chr{c}, a}, b}}

def hs.str.esc(m: Maybe<&2, hs.Esc>, more: String -> Maybe<&2, W.wr.Two>) -> Maybe<&2, W.wr.Two>:
  match m:
    case None{}:
      None{}
    case Some{hs.Esc{c, rest}}:
      hs.str.put(c, more(rest))

# a string's characters (the text after its opening quote), and what
# follows its closing quote; fuel: the text's length
def hs.str(+fuel: Nat, s: String) -> Maybe<&2, W.wr.Two>:
  match fuel s:
    case 0n x:
      None{}
    case 1n+p SNil{}:
      None{}
    case 1n+p SCon{Chr{+c}, +t}:
      W.wr.if(Maybe<&2, W.wr.Two>, U32.is_eq(c, 34), u => Some{W.wr.Two{"", t}}, u =>
      W.wr.if(Maybe<&2, W.wr.Two>, U32.is_eq(c, 92), u => hs.str.esc(hs.esc(t), rest => hs.str(p, rest)), u =>
        hs.str.put(Some{c}, hs.str(p, t))))

def hs.tok.cons(k: hs.Tok, m: Maybe<&2, List<&2, hs.Tok>>) -> Maybe<&2, List<&2, hs.Tok>>:
  match m:
    case None{}:
      None{}
    case Some{ts}:
      Some{k <> ts}

def hs.tok.str(m: Maybe<&2, W.wr.Two>, more: String -> Maybe<&2, List<&2, hs.Tok>>) -> Maybe<&2, List<&2, hs.Tok>>:
  match m:
    case None{}:
      None{}
    case Some{W.wr.Two{s, rest}}:
      hs.tok.cons(hs.TStr{s}, more(rest))

def hs.tok.int(neg: Bool, r: String & String, more: String -> Maybe<&2, List<&2, hs.Tok>>) -> Maybe<&2, List<&2, hs.Tok>>:
  match r:
    case (ds, rest):
      hs.tok.cons(hs.TInt{Bool.pick(String, neg, "-", "") ++ ds}, more(rest))

def hs.tok.id(r: String & String, more: String -> Maybe<&2, List<&2, hs.Tok>>) -> Maybe<&2, List<&2, hs.Tok>>:
  match r:
    case (id, rest):
      hs.tok.cons(hs.TId{id}, more(rest))

def hs.next.digit(s: String) -> Bool:
  match s:
    case SCon{Chr{c}, t}:
      hs.digit(c)
    case SNil{}:
      False{}

# a text's tokens; fuel: its length
def hs.toks(+fuel: Nat, s: String) -> Maybe<&2, List<&2, hs.Tok>>:
  match fuel s:
    case 0n SNil{}:
      Some{[]}
    case 0n SCon{c, t}:
      None{}
    case 1n+p SNil{}:
      Some{[]}
    case 1n+p SCon{Chr{+c}, +t}:
      W.wr.if(Maybe<&2, List<&2, hs.Tok>>, U32.is_eq(c, 32), u => hs.toks(p, t), u =>
      W.wr.if(Maybe<&2, List<&2, hs.Tok>>, U32.is_eq(c, 40), u => hs.tok.cons(hs.TOpen{}, hs.toks(p, t)), u =>
      W.wr.if(Maybe<&2, List<&2, hs.Tok>>, U32.is_eq(c, 41), u => hs.tok.cons(hs.TClose{}, hs.toks(p, t)), u =>
      W.wr.if(Maybe<&2, List<&2, hs.Tok>>, U32.is_eq(c, 34), u => hs.tok.str(hs.str(String.length(t), t), rest => hs.toks(p, rest)), u =>
      W.wr.if(Maybe<&2, List<&2, hs.Tok>>, U32.is_eq(c, 45) && hs.next.digit(t), u => hs.tok.int(True{}, hs.digits(t), rest => hs.toks(p, rest)), u =>
      W.wr.if(Maybe<&2, List<&2, hs.Tok>>, hs.digit(c), u => hs.tok.int(False{}, hs.digits(SCon{Chr{c}, t}), rest => hs.toks(p, rest)), u =>
      W.wr.if(Maybe<&2, List<&2, hs.Tok>>, hs.idc(c), u => hs.tok.id(hs.ident(SCon{Chr{c}, t}), rest => hs.toks(p, rest)), u =>
        None{})))))))

# what the atoms between two parentheses are: one atom, or a constructor
# applied to the rest
def hs.app(xs: List<&2, hs.V>) -> Maybe<&2, hs.V>:
  match xs:
    case Con{x, Nil{}}:
      Some{x}
    case Con{hs.C{name, Nil{}}, args}:
      Some{hs.C{name, args}}
    case x:
      None{}

def hs.close(m: Maybe<&2, hs.V>, stack: List<&2, List<&2, hs.V>>, more: List<&2, hs.V> -> List<&2, List<&2, hs.V>> -> Maybe<&2, hs.V>) -> Maybe<&2, hs.V>:
  match m stack:
    case Some{v} Con{up, rest}:
      more(v <> up, rest)
    case a b:
      None{}

def hs.end(stack: List<&2, List<&2, hs.V>>, cur: List<&2, hs.V>) -> Maybe<&2, hs.V>:
  match stack:
    case Nil{}:
      hs.app(List.reverse(&2, hs.V, cur))
    case x:
      None{}

# tokens as a value: cur, the atoms so far at this depth (last first);
# stack, the same of the depths around it
def hs.go(ts: List<&2, hs.Tok>, cur: List<&2, hs.V>, stack: List<&2, List<&2, hs.V>>) -> Maybe<&2, hs.V>:
  match ts:
    case Nil{}:
      hs.end(stack, cur)
    case Con{hs.TOpen{}, t}:
      hs.go(t, [], cur <> stack)
    case Con{hs.TClose{}, t}:
      hs.close(hs.app(List.reverse(&2, hs.V, cur)), stack, c2 => s2 => hs.go(t, c2, s2))
    case Con{hs.TInt{s}, t}:
      hs.go(t, hs.I{s} <> cur, stack)
    case Con{hs.TStr{s}, t}:
      hs.go(t, hs.S{s} <> cur, stack)
    case Con{hs.TId{s}, t}:
      hs.go(t, hs.C{s, []} <> cur, stack)

def hs.read.toks(m: Maybe<&2, List<&2, hs.Tok>>) -> Maybe<&2, hs.V>:
  match m:
    case None{}:
      None{}
    case Some{ts}:
      hs.go(ts, [], [])

# the value a text shows
def hs.read(+s: String) -> Maybe<&2, hs.V>:
  hs.read.toks(hs.toks(String.length(s), s))

# A value's parts
# ---------------

def hs.name(v: hs.V) -> String:
  match v:
    case hs.C{n, args}:
      n
    case x:
      ""

def hs.args(v: hs.V) -> List<&2, hs.V>:
  match v:
    case hs.C{n, args}:
      args
    case x:
      []

# the n-th argument (from 0)
def hs.arg(v: hs.V, n: Nat) -> Maybe<&2, hs.V>:
  List.get(&2, hs.V, hs.args(v), n)

# an Int's digits
def hs.int(m: Maybe<&2, hs.V>) -> Maybe<&2, String>:
  match m:
    case Some{hs.I{ds}}:
      Some{ds}
    case x:
      None{}

# a Maybe Int's digits: None for Nothing
def hs.mint(m: Maybe<&2, hs.V>) -> Maybe<&2, String>:
  match m:
    case Some{hs.C{n, Con{hs.I{ds}, Nil{}}}}:
      Some{ds}
    case x:
      None{}

def hs.str.of(m: Maybe<&2, hs.V>) -> Maybe<&2, String>:
  match m:
    case Some{hs.S{s}}:
      Some{s}
    case x:
      None{}

# a Maybe Text
def hs.mstr(m: Maybe<&2, hs.V>) -> Maybe<&2, String>:
  match m:
    case Some{hs.C{n, Con{hs.S{s}, Nil{}}}}:
      Some{s}
    case x:
      None{}

def hs.bool(m: Maybe<&2, hs.V>) -> Maybe<&2, Bool>:
  match m:
    case Some{hs.C{n, Nil{}}}:
      Some{String.eq(n, "True")}
    case x:
      None{}
