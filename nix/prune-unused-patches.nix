# Cargo records unused [patch.*] entries under [[patch.unused]] in Cargo.lock.
# nixpkgs' importCargoLock only vendors [[package]] entries, so offline Cargo fails when
# Cargo.toml still references those unvendored git patches. This helper strips [[patch.unused]]
# from Cargo.lock and removes the corresponding unused entries from Cargo.toml so `--locked`
# builds succeed cleanly without affecting any active dependency.
{ lib, src }:
let
  rawLock = builtins.readFile "${src}/Cargo.lock";
  parsedLock = builtins.fromTOML rawLock;
  unusedNames = map (p: p.name) ((parsedLock.patch or { }).unused or [ ]);
  hasUnused = unusedNames != [ ];
  cleanedLock =
    if hasUnused then
      (builtins.head (lib.splitString "\n[[patch.unused]]" rawLock)) + "\n"
    else
      rawLock;
in
{
  cargoLock = {
    lockFileContents = cleanedLock;
    allowBuiltinFetchGit = true;
  };

  postPatch = lib.optionalString hasUnused ''
    cp ${builtins.toFile "Cargo.lock" cleanedLock} Cargo.lock
    awk '
      BEGIN {
        ${lib.concatMapStringsSep "\n        " (n: ''unused["${n}"] = 1;'') unusedNames}
      }
      /^\[patch\./ { in_patch = 1; print; next }
      /^\[/ { in_patch = 0; print; next }
      in_patch && /^[A-Za-z0-9_-]+[[:space:]]*=/ {
        name = $0
        sub(/[[:space:]]*=.*$/, "", name)
        if (name in unused) next
      }
      { print }
    ' Cargo.toml > Cargo.toml.patched
    mv Cargo.toml.patched Cargo.toml
  '';
}
