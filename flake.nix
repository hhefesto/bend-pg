{
  description = "bend-pg: PostgreSQL through psql in Bend (postgresql-simple): queries with arguments as psql variables, statements sent as written, DATABASE_URL and its password, Int64 as servant reads it";

  inputs = {
    # the pinned Bend (2.0.39, with BendTT for --verdict), as mugen-app's
    bend-frp.url = "github:hhefesto/bend-frp";
    nixpkgs.follows = "bend-frp/nixpkgs";
    bend-json = { url = "github:hhefesto/bend-json"; inputs.bend-frp.follows = "bend-frp"; };
    bend-wire = { url = "github:hhefesto/bend-wire"; inputs.bend-frp.follows = "bend-frp"; };
    bend-text = { url = "github:hhefesto/bend-text"; inputs.bend-frp.follows = "bend-frp"; };
  };

  outputs = inputs@{ self, nixpkgs, bend-frp, ... }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
      lib = pkgs.lib;
      bend = bend-frp.packages.${system}.bend;
      # the libraries this one imports (../bend-NAME/), put beside it
      deps = [ "json" "wire" "text" ];
      modules = [ "Pg" "Conn" "Int" "Script" "Sq" "Shown" ];
      # modules over foreign (C) effects: the check names those defs, and
      # nothing else may fail
      foreign = [  ];
      # run `script` in a writable copy of the source, its libraries beside it
      inSource = name: tools: script:
        pkgs.runCommand "bend-pg-${name}" { nativeBuildInputs = [ bend ] ++ tools; } ''
          export HOME=$TMPDIR BEND_NO_TELEMETRY=1
          mkdir w
          cp -r ${self} w/bend-pg
          ${lib.concatMapStrings (x: "cp -r ${inputs."bend-${x}"} w/bend-${x}\n") deps}
          chmod -R u+w w
          cd w/bend-pg
          ${script}
          touch $out
        '';
    in {
      # the source, to put beside a Bend program as bend-pg/
      packages.${system}.default = pkgs.runCommand "bend-pg" { } ''
        cp -r ${self} $out
        chmod u+w $out
        rm -f $out/flake.nix $out/flake.lock
      '';

      checks.${system} = {
        # its laws, proved, rechecked by the BendTT kernel
        proofs = inSource "proofs" [ ] ''
          bend PROOF.bend --verdict 2>&1 | tee proof.log
          grep -qx 'ALL PROOFS CHECK' proof.log
        '';
        # each mistake in probe/mutants/ caught by the laws
        mutants = inSource "mutants" [ pkgs.bash pkgs.patch ] ''
          bash ./mutants.sh
        '';
        # DATABASE_URL's password and passfile line, on sample URLs
        conn = inSource "conn" [ pkgs.diffutils ] ''
          bend probe/Conn.bend > got 2>&1
          diff probe/conn.expected got
        '';
        # Int64 read as servant reads a capture (the Haskell backend's answers)
        int = inSource "int" [ pkgs.clang ] ''
          bend probe/Int.bend -o int
          ./int | tee out
          ! grep -v '^ok' out
        '';
        # a live, throwaway PostgreSQL: statements as written reach the server
        # byte for byte (its log), queries with arguments read back
        statements = inSource "statements" [ pkgs.clang pkgs.postgresql pkgs.diffutils pkgs.gawk pkgs.bash ] ''
          bend probe/Statements.bend -o stm
          bash probe/statements.sh ./stm
        '';
        modules = inSource "modules" [ ] (lib.concatMapStrings (m: ''
          echo "== ${m}"
          bend ${m}.bend --check-only 2>&1 | tee m.log
          grep -q 'ALL PROOFS CHECK' m.log
        '') modules + lib.concatMapStrings (m: ''
          echo "== ${m} (foreign effects)"
          bend ${m}.bend --check-only 2>&1 | tee m.log || true
          grep -q '^defs that depend on foreign effects: ' m.log
          ! grep -v -e '^SOME PROOFS FAIL$' -e '^Error: [0-9]* defs\? rel[a-z]* on unsafe or foreign code:$' \
            -e '^defs that depend on foreign effects: ' m.log
        '') foreign);
      };
    };
}
