import Base
import ../Pg.bend as P
import ../../bend-json/Json.bend as J

# Pg on a live, throwaway database (DATABASE_URL; probe/statements.sh makes
# one, with log_statement = 'all'): statements as written (pg.raw), whose
# text the server's log must show byte for byte (probe/statements.expected);
# then queries with arguments (a quote, a NULL, a ";"), their JSON read
# back; a failing one; times as aeson writes them.

def show(r: Result<&2, &2, String, J.js.Json>) -> String:
  match r:
    case Fail{e}:
      "FAIL " ++ String.take(e, 40n)
    case Done{j}:
      "ok " ++ J.js.show(j)

def out(o: P.pg.Out) -> String:
  match o:
    case P.pg.Out{st, out, err}:
      "status " ++ U32.show(st) ++ " " ++ out

def main() -> IO(Unit):
  do IO<Unit>:
    url : String <- IO.try(String, IO.get_env("DATABASE_URL"))
    +cfg : P.pg.Cfg = P.pg.Cfg{"psql", url}
    r : P.pg.Out <- P.pg.exec(cfg, True{}, P.pg.raw(["CREATE TABLE t ( a text ,  b int )", "INSERT INTO t VALUES (';', 1), ('$1', 2), (E'\\\\', 3)", "SELECT count(*)\n  FROM t", "SELECT 'x;y' AS \"semi;colon\""]))
    IO.print(out(r))
    a : Result<&2, &2, String, J.js.Json> <- P.pg.one(cfg, P.pg.Q{"SELECT jsonb_build_array($1::text, $2::text, $3::int, $1 || '!', (SELECT count(*) FROM t))", [Some{"it's; DROP TABLE t --"}, None{}, Some{"42"}]})
    IO.print(show(a))
    b : Result<&2, &2, String, J.js.Json> <- P.pg.one(cfg, P.pg.Q{"SELECT nope", []})
    IO.print(show(b))
    c : Result<&2, &2, String, J.js.Json> <- P.pg.one(cfg, P.pg.Q{"SELECT coalesce(jsonb_agg(jsonb_build_array(a, b) ORDER BY b), '[]') FROM t", []})
    IO.print(show(c))
    IO.print(P.pg.time("2026-07-09T18:04:05.123400") ++ " " ++ P.pg.time("2026-07-09T18:04:05.000000") ++ " " ++ P.pg.time("2026-07-09T18:04:05.000001"))
