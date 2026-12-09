# The proofs of PROPOSED.bend. Nothing here is trusted: `bend PROOF.bend`
# checks every def, `--verdict` rechecks them with BendTT's kernel.

import Base
import ./Pg.bend as P
import ./PROPOSED.bend as Proposed

# joining text is associative
law append_assoc:
  for +x: String
  for +y: String
  for +z: String
  {String.append(x, String.append(y, z)) == String.append(String.append(x, y), z) : String}

def append_assoc(x, y, z):
  match x:
    case SNil{}:
      {==}
    case SCon{h, t}:
      %append_assoc(t, y, z) : {SCon{h, String.append(t, String.append(y, z))} == SCon{h, _} : String}
      {==}

def Proposed.raw_append(a, b):
  match a:
    case Nil{}:
      {==}
    case Con{+s, +t}:
      %append_assoc(s, String.append("\n\\g\n", P.pg.raw.text(t)), P.pg.raw.text(b)) : {P.pg.raw.text(List.append(&2, String, Con{s, t}, b)) == _ : String}
      %append_assoc("\n\\g\n", P.pg.raw.text(t), P.pg.raw.text(b)) : {P.pg.raw.text(List.append(&2, String, Con{s, t}, b)) == String.append(s, _) : String}
      %Proposed.raw_append(t, b) : {P.pg.raw.text(List.append(&2, String, Con{s, t}, b)) == String.append(s, String.append("\n\\g\n", _)) : String}
      {==}

def Proposed.raw_nil():
  {==}

def Proposed.raw_vars(ss):
  {==}

def Proposed.raw_values():
  {==}

def Proposed.subst_values():
  {==}

def Proposed.echo_values():
  {==}

def Proposed.echo_alone():
  {==}
