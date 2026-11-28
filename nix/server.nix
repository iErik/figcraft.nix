# FigCraft collaboration server (`figcraft-server`), headless standalone binary built from
# https://github.com/storytold/figcraft.
{
  lib,
  rustPlatform,
  src,
  buildSha ? "",
}:

let
  version = (builtins.fromTOML (builtins.readFile "${src}/Cargo.toml")).workspace.package.version;
  cargoSetup = import ./prune-unused-patches.nix { inherit lib src; };
in
rustPlatform.buildRustPackage {
  pname = "figcraft-server";
  inherit version src;

  inherit (cargoSetup) cargoLock postPatch;

  cargoBuildFlags = [
    "--locked"
    "-p"
    "figcraft-server"
  ];

  doCheck = false;

  strictDeps = true;

  env = {
    FIGCRAFT_BUILD_SHA = buildSha;
  };

  postInstall = ''
    doc=$out/share/doc/figcraft-server
    for f in LICENSE-MIT LICENSE-APACHE NOTICE docs/server.md; do
      if [ -f "$f" ]; then install -Dm644 "$f" "$doc/$(basename "$f")"; fi
    done
  '';

  meta = {
    description = "Standalone collaboration server for FigCraft";
    homepage = "https://getartcraft.com/apps/figcraft";
    license = with lib.licenses; [
      mit
      asl20
    ];
    sourceProvenance = with lib.sourceTypes; [ fromSource ];
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
    mainProgram = "figcraft-server";
  };
}
