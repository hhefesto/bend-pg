import Base
import ./Pg.bend as P
import ../bend-wire/Wire.bend as W

# Script: a transaction as a psql script with steps: statements, values
# kept from one statement for the next, and branches (psql's own \gset and
# \if), run by one psql in one transaction (--single-transaction: a failure
# anywhere rolls all of it back).
#
# What it means. A script is a list of steps (`db.S`), run in order:
#
#   db.Run{sql, args}       a statement
#   db.Let{pre, sql, args}  a query of one row: each column `c` becomes the
#                           psql variable `pre` ++ `c`, which later
#                           statements name as :'prec' (a quoted literal)
#   db.Ans{sql, args}       a query of one row, one column `r`: the script's
#                           answer, printed as it is (no newline after it)
#   db.If{var}, db.Else{}, db.End{}
#                           psql's \if on a variable (t or f): the steps
#                           between run or not
#
# An argument ($1, $2, ...: a text) is written into the statement as a
# quoted literal, every `'` in it doubled (`db.lit`), and the script first
# sets standard_conforming_strings on, under which a literal ends at its
# first undoubled quote and nothing else in it is special: a value cannot
# be read as SQL. (Pg.bend passes arguments as psql variables on psql's
# command line, where one argument holds 128 KB at most; here they travel
# in the script, on psql's stdin, so a long text is an argument like any
# other.)
#
# Every def is prefixed `db.` (a program's defs share one namespace).

type db.S is Data:
  db.Run{sql: String, args: List<&2, String>}
  db.Let{pre: String, sql: String, args: List<&2, String>}
  db.Ans{sql: String, args: List<&2, String>}
  db.If{var: String}
  db.Else{}
  db.End{}

# a text as a quoted literal
def db.lit.one(quote: Bool, +c: U32, rest: String) -> String:
  match quote:
    case True{}:
      SCon{Chr{39}, SCon{Chr{39}, rest}}
    case False{}:
      SCon{Chr{c}, rest}

def db.lit.go(s: String) -> String:
  match s:
    case SNil{}:
      "'"
    case SCon{Chr{+c}, t}:
      db.lit.one(U32.is_eq(c, 39), c, db.lit.go(t))

def db.lit(s: String) -> String:
  SCon{Chr{39}, db.lit.go(s)}

def db.nth(xs: List<&2, String>, n: Nat) -> String:
  match xs n:
    case Nil{} k:
      "NULL"
    case Con{x, t} 0n:
      db.lit(x)
    case Con{x, t} 1n+p:
      db.nth(t, p)

def db.digit(+c: U32) -> Bool:
  Bool.not(U32.is_lt(c, 48)) && U32.is_lt(c, 58)

def db.num.at(d: Bool, +c: U32, +t: String, +n: Nat, more: Unit -> Nat & String) -> Nat & String:
  match d:
    case True{}:
      more(Unit{})
    case False{}:
      (n, SCon{Chr{c}, t})

# the digits at the head of a text as a number, and what follows
def db.num(s: String, +n: Nat) -> Nat & String:
  match s:
    case SNil{}:
      (n, "")
    case SCon{Chr{+c}, +t}:
      db.num.at(db.digit(c), c, t, n, u => db.num(t, Nat.add(Nat.mul(n, 10n), U32.to_nat((c - 48 : U32)))))

def db.starts.digit(s: String) -> Bool:
  match s:
    case SCon{Chr{c}, t}:
      db.digit(c)
    case SNil{}:
      False{}

def db.subst.arg(r: Nat & String, +args: List<&2, String>, more: String -> String) -> String:
  match r:
    case (n, rest):
      db.nth(args, Nat.sub(n, 1n)) ++ more(rest)

# a statement with each $n replaced by its argument's literal (fuel: the
# statement's length, which bounds the steps)
def db.subst(+fuel: Nat, s: String, +args: List<&2, String>) -> String:
  match fuel s:
    case 0n x:
      x
    case 1n+p SNil{}:
      ""
    case 1n+p SCon{Chr{+c}, +t}:
      W.wr.if(String, U32.is_eq(c, 36) && db.starts.digit(t),
        u => db.subst.arg(db.num(t, 0n), args, rest => db.subst(p, rest, args)),
        u => SCon{Chr{c}, db.subst(p, t, args)})

def db.sql(+sql: String, +args: List<&2, String>) -> String:
  db.subst(String.length(sql), sql, args)

def db.step(s: db.S) -> String:
  match s:
    case db.Run{sql, args}:
      db.sql(sql, args) ++ ";\n"
    case db.Let{pre, sql, args}:
      db.sql(sql, args) ++ " \\gset " ++ pre ++ "\n"
    case db.Ans{sql, args}:
      db.sql(sql, args) ++ " \\gset pg_\n"
    case db.If{v}:
      "\\if :" ++ v ++ "\n"
    case db.Else{}:
      "\\else\n"
    case db.End{}:
      "\\endif\n"

def db.steps(ss: List<&2, db.S>) -> String:
  match ss:
    case Nil{}:
      "\\if :{?pg_r}\n\\echo -n :pg_r\n\\endif\n"
    case Con{s, t}:
      db.step(s) ++ db.steps(t)

# the script's text, as psql reads it
def db.text(ss: List<&2, db.S>) -> String:
  "SET standard_conforming_strings = on;\n" ++ db.steps(ss)

def db.out(o: P.pg.Out) -> Result<&2, &2, String, String>:
  match o:
    case P.pg.Out{+st, out, err}:
      Bool.pick(Result<&2, &2, String, String>, U32.is_eq(st, 0), Done{out}, Fail{err})

# the script run: what its Ans printed, or psql's complaint
def db.exec(+cfg: P.pg.Cfg, ss: List<&2, db.S>) -> IO(Result<&2, &2, String, String>):
  IO.bind(P.pg.Out, Result<&2, &2, String, String>, P.pg.exec(cfg, True{}, P.pg.Script{db.text(ss), []}),
    o => IO.pure(Result<&2, &2, String, String>, db.out(o)))

# a Bool as an argument
def db.b(b: Bool) -> String:
  match b:
    case True{}:
      "true"
    case False{}:
      "false"
