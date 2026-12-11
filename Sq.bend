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

# a Double, as aeson writes one that goes through a Value (a record's
# field): a whole number as its digits; else, with x = 0.DIGITS * 10^p,
# the plain decimal when p is 0 to 7 (0.1 <= |x| < 10^7), and D.DDDe(p-1)
# otherwise (5.0e-2, 1.25000005e7); NaN as null, and the infinities as
# the texts "+inf" and "-inf" (aeson 2.2's realFloatToJSON). The digits
# are PostgreSQL's shortest that read back the same (as Haskell's). `e`:
# an expression of a double precision
def sq.dbl(e: String) -> String:
  "(SELECT (CASE WHEN q_.x = 'NaN'::float8 THEN 'null' WHEN q_.x = 'Infinity'::float8 THEN '\"+inf\"' WHEN q_.x = '-Infinity'::float8 THEN '\"-inf\"' WHEN q_.x = 0 THEN '0' ELSE (CASE WHEN q_.x < 0 THEN '-' ELSE '' END) || (CASE WHEN q_.p >= length(q_.ds) THEN q_.ds || repeat('0', q_.p - length(q_.ds)) WHEN q_.p >= 1 AND q_.p <= 7 THEN left(q_.ds, q_.p) || '.' || substr(q_.ds, q_.p + 1) WHEN q_.p = 0 THEN '0.' || q_.ds ELSE left(q_.ds, 1) || '.' || (CASE WHEN length(q_.ds) = 1 THEN '0' ELSE substr(q_.ds, 2) END) || 'e' || (q_.p - 1)::text END) END)::json FROM (SELECT w_.x, rtrim(ltrim(w_.ip || w_.fp, '0'), '0') AS ds, length(w_.ip) + w_.ex - (length(w_.ip || w_.fp) - length(ltrim(w_.ip || w_.fp, '0'))) AS p FROM (SELECT v_.x, split_part(split_part(v_.t, 'e', 1), '.', 1) AS ip, split_part(split_part(v_.t, 'e', 1), '.', 2) AS fp, coalesce(nullif(split_part(v_.t, 'e', 2), ''), '0')::int AS ex FROM (SELECT u_.x, abs(u_.x)::text AS t FROM (SELECT (" ++ e ++ ")::float8 AS x) u_) v_) w_) q_)"
