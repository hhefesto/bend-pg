# Pg's laws, proposed (for the human to move into a LAWS.bend, reword or
# drop): PROOF.bend proves them.

import Base
import ./Pg.bend as P

# Statements as written (pg.raw): the text of two lists of statements is the
# text of the first, then of the second (a morphism of lists into text, so
# a statement is never lost, doubled or moved), and no statements is no
# text.
law raw_append:
  for +a: List<&2, String>
  for +b: List<&2, String>
  {P.pg.raw.text(List.append(&2, String, a, b)) == String.append(P.pg.raw.text(a), P.pg.raw.text(b)) : String}

law raw_nil:
  {P.pg.raw.text([]) == "" : String}

# A statements script carries no variables: nothing given to psql but the
# text.
law raw_vars:
  for ss: List<&2, String>
  {P.pg.raw(ss) == P.pg.Script{P.pg.raw.text(ss), []} : P.pg.Script}

# What it is on statements with a ";" inside a literal, a "$1", a backslash
# and a line break: each as it is, then its \g (no ";" added, nothing
# substituted).
law raw_values:
  {P.pg.raw.text(["SELECT ';', '$1'", "SELECT E'\\\\n'\n  , 2"]) == "SELECT ';', '$1'\n\\g\nSELECT E'\\\\n'\n  , 2\n\\g\n" : String}

# One value echoed (pg.echo): the queries before it as pg.script writes
# them, then the query, its arguments numbered after theirs (v2 here, not
# v1 again), a NULL the word NULL; then psql's \gset and \echo -n (no
# newline printed after the value), skipped when the value is NULL.
law echo_values:
  {P.pg.echo([P.pg.Q{"SELECT $1", [Some{"a"}]}], P.pg.Q{"SELECT $1 || $2 AS r", [Some{"b"}, None{}]})
     == P.pg.Script{"SELECT :'v1';\nSELECT :'v2' || NULL AS r \\gset pg_\n\\if :{?pg_r}\n\\echo -n :pg_r\n\\endif\n", ["-v", "v1=a", "-v", "v2=b"]} : P.pg.Script}

# With no queries before it, the query alone.
law echo_alone:
  {P.pg.echo([], P.pg.Q{"SELECT 'x' AS r", []}) == P.pg.Script{"SELECT 'x' AS r \\gset pg_\n\\if :{?pg_r}\n\\echo -n :pg_r\n\\endif\n", []} : P.pg.Script}

# Queries with placeholders: an argument becomes a psql variable, never SQL
# text; a NULL the word NULL.
law subst_values:
  {P.pg.subst("SELECT $1, $2, '$x', $12", [Some{"it's"}, None{}], 3n) == "SELECT :'v4', NULL, '$x', NULL" : String}
