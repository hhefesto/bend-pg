import Base
import ../bend-wire/Wire.bend as W

# Sq: SQL written as the Haskell backend's JSON is written (aeson's), so a
# query's value is a reply's body byte for byte.
#
#   sq.obj(fields)   a record: aeson writes a record's keys in order of
#                    their names, so the fields are sorted here and may be
#                    listed as their type declares them
#   sq.arr(select)   a list: the select's rows, each one JSON column, in
#                    the select's order (no row: [])
#   sq.ts(e)         a UTCTime: ISO 8601, the fraction without its
#                    trailing zeros (none when it is zero), then Z
#
# PostgreSQL's row_to_json and array_to_json write no space between items,
# as aeson does not; json_build_object and json_agg do, so they are not
# used.
#
# Every def is prefixed `sq.` (a program's defs share one namespace).

def sq.f(k: String, e: String) -> W.wr.Two:
  W.wr.Two{k, e}

def sq.le(a: W.wr.Two, b: W.wr.Two) -> Bool:
  match a b:
    case W.wr.Two{ka, ea} W.wr.Two{kb, eb}:
      String.is_le(ka, kb)

def sq.cols(fs: List<&2, W.wr.Two>) -> List<&2, String>:
  match fs:
    case Nil{}:
      []
    case Con{W.wr.Two{k, e}, t}:
      ("(" ++ e ++ ") AS \"" ++ k ++ "\"") <> sq.cols(t)

def sq.obj(fs: List<&2, W.wr.Two>) -> String:
  "(SELECT row_to_json(o_) FROM (SELECT " ++ String.join(sq.cols(List.sort(~W.wr.Two, ~sq.le, fs)), ", ") ++ ") o_)"

def sq.arr(select: String) -> String:
  "array_to_json(ARRAY(" ++ select ++ "))"

def sq.ts(e: String) -> String:
  "(rtrim(rtrim(to_char((" ++ e ++ ") AT TIME ZONE 'UTC', 'YYYY-MM-DD\"T\"HH24:MI:SS.US'), '0'), '.') || 'Z')"

# a reply: 200 and a JSON value
def sq.ok(e: String) -> String:
  "'200j' || (" ++ e ++ ")::text"
