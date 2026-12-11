# pg: PostgreSQL through psql (postgresql-simple)

**What it means.** A query (`pg.Q{sql, args}`) is SQL with placeholders
`$1..$n` and its arguments, each a text or NULL; a script is queries run one
after another by one psql, in one transaction when it says so (psql's
`--single-transaction`: a failure anywhere rolls all of it back). What a
script answers is the text its queries printed (psql's unaligned,
tuples-only output); the queries make it one JSON value, read back with
bend-json (`pg.run`, `pg.one`, `pg.rows`, `pg.col`, `pg.text`, ...).

The arguments never enter the SQL's text: each is a psql variable (`-v
vK=text`) and the SQL names it `:'vK'`, which psql writes as a quoted
literal (PQescapeLiteral); a NULL is the word NULL. So a value cannot be
read as SQL.

**Statements as written** (`pg.raw`): a script whose statements reach the
server byte for byte, each followed by psql's `\g` (a `;` would be sent
too): for SQL whose very text matters, as a schema one backend must create
as another did, statement for statement, as PostgreSQL's log shows them.
Nothing is substituted and no variables are given.

**One value, printed as it is** (`pg.echo`, `pg.value`): psql ends each row
it prints with a newline, which a program that sends what psql printed on
as it is (an HTTP body PostgreSQL wrote) would have to cut, a pass over all
of it. A query whose answer is one value (one row, its one column named
`r`) is echoed instead: psql keeps the row (`\gset`) and prints it with no
newline after it (`\echo -n`); psql writes a variable's value into a
backslash command as it is, not read again (quotes, backslashes, `:v1`,
`\g`, a backquote come out as they went in). A NULL value prints nothing;
none or more than one row is psql's error. `pg.value(cfg, one, qs, q)`
runs the queries `qs`, then `q`, and answers `q`'s value (or psql's
complaint). docxty's backend sends a 1.8 MB patient list this way: cutting
the newline in Bend cost it 100 ms of 190.

`Conn.bend` (`cn.`): DATABASE_URL's parts; `cn.bare(u)` is the URL with no
password, `cn.line(u)` the passfile's line for it (`*:*:*:user:password`,
percent-decoded, `:` and `\` escaped), so a program can put the password in
PGPASSFILE and keep it off psql's command line. `Int.bend` (`in.`): a 64-bit
integer as servant and aeson read one (an id in a path), held as its digits,
since a Bend Nat past 2^48-1 stops the program.

**A transaction with branches** (`Script.bend`, `db.*`): a list of steps
run by one psql in one transaction: statements, a row kept as psql
variables for the statements after it (`\gset`), `\if` on one of them, and
the script's answer (one value, printed as it is). Arguments are written
into the script as quoted literals (every `'` doubled, under
`standard_conforming_strings = on`), so they travel on psql's stdin and a
text of any length is an argument like any other (a psql variable on the
command line holds 128 KB at most).

**JSON written by PostgreSQL as aeson writes it** (`Sq.bend`, `sq.*`): SQL
text for a record (`sq.obj`: its keys in order of their names, as aeson's
generic `toJSON` has them), a list (`sq.arr`), a UTCTime (`sq.ts`), with
`row_to_json` and `array_to_json` (no space between items, as aeson
writes), so a query's value is a response's body byte for byte.

**A Haskell value in a column** (`Shown.bend`, `hs.*`): what persistent's
`derivePersistField` stores (the text `show` writes of a data type's
value), read back: a constructor and its arguments, numbers, strings with
Haskell's escapes.

Written for xpsOasis (its `server/`), whose comparison against its Haskell
backend checks the three (`server/test/cases/*.txt`).

**Laws** (`PROPOSED.bend`, proved in `PROOF.bend`; `bend PROOF.bend
--verdict`: ALL PROOFS CHECK): `raw_append` (the text of two lists of
statements is the first's, then the second's: none is lost, doubled or
moved), `raw_nil`, `raw_vars` (no variables), `raw_values` (a `;` inside a
literal, a `$1`, a backslash and a line break, each as it is),
`subst_values` (arguments as variables, NULL as NULL, `$x` left, a
placeholder past the arguments NULL), `echo_values` (the queries before as
`pg.script` writes them, the echoed one's arguments numbered after theirs,
then `\gset` and `\echo -n`, skipped for NULL), `echo_alone`. Mutants
(`./mutants.sh`, each caught): raw-ends-with-semicolon,
raw-drops-the-rest, raw-has-a-variable, raw-in-reverse,
subst-quotes-in-text, echo-keeps-the-newline, echo-of-null-prints-its-name,
echo-restarts-numbering, echo-drops-the-queries, count-ignores-arguments.

**Checked.** `probe/statements.sh` on a throwaway PostgreSQL with
`log_statement = 'all'`: the statements `pg.raw` sent are, in the server's
log, the texts given, byte for byte (`probe/statements.expected`),
queries with a quote, a NULL and a `;` read back, and values echoed to the
byte with no newline after them (a value with quotes, backslashes, `:v1`,
`\g`, a backquote and spaces; a NULL; no row; queries before it in one
transaction) (`probe/statements.out`).
`probe/Conn.bend` (sample URLs, `probe/conn.expected`), `probe/Int.bend`
(the Haskell backend's answers to path pieces).

Outside Bend: `psql` (every query), as a program run by `Process.run`.

## This repository

Written for directo's Bend backend (the store's Servant backend ported to
Bend) and used by docxty's: `Pg.bend`, `Conn.bend` and `Int.bend` were
copies in both, made a library of their own (12-09). The libraries it is
written with: [bend-json](https://github.com/hhefesto/bend-json),
[bend-text](https://github.com/hhefesto/bend-text),
[bend-wire](https://github.com/hhefesto/bend-wire).

**Using it.** Bend imports by path: clone this repository as `bend-pg/`
beside your code, with the ones it imports beside it (`bend-json/`,
`bend-text/`, `bend-wire/`), and import it: `import ../bend-pg/Pg.bend as P`.
In a Nix build, copy the flake's source (or its `packages.default`) there.

**Checks** (`nix flake check`, with the pinned Bend 2.0.39):
`bend PROOF.bend --verdict`; `./mutants.sh`; the probes above (the
statements one on its own PostgreSQL); `bend FILE.bend --check-only` on
each module.

**License**: MIT (`LICENSE`).
