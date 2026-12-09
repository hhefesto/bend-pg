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

# Queries with placeholders: an argument becomes a psql variable, never SQL
# text; a NULL the word NULL.
law subst_values:
  {P.pg.subst("SELECT $1, $2, '$x', $12", [Some{"it's"}, None{}], 3n) == "SELECT :'v4', NULL, '$x', NULL" : String}
