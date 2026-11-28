{
  description = "Nix flake for FigCraft — open-source interface design and prototyping tool in pure Rust (ArtCraft suite)";

  inputs = {
    # FigCraft uses Rust edition 2024 and requires rustc >= 1.95, so this flake tracks unstable.
    # Consumers on a compatible channel can retarget it via:
    #   inputs.figcraft.inputs.nixpkgs.follows = "nixpkgs";
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    # Upstream FigCraft source, pinned to the latest stable release tag.
    figcraft-src = {
      url = "github:storytold/figcraft/v0.18.1";
      flake = false;
    };

    # Optional embedded fonts (CRAFT_FONTS_DIR), pinned to craft-fonts-ref from
    # storytold/figcraft/.github/workflows/release.yml.
    craft-fonts = {
      url = "github:storytold/craft-fonts/37827adc41fd165f9a9234ac40f94dbad353aa69";
      flake = false;
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      figcraft-src,
      craft-fonts,
    }:
    let
      inherit (nixpkgs) lib;

      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];

      # AppStream metadata carries a reproducible release date derived from the upstream source.
      buildDate =
        let
          d = figcraft-src.lastModifiedDate or "";
        in
        if builtins.stringLength d >= 8 then
          "${builtins.substring 0 4 d}-${builtins.substring 4 2 d}-${builtins.substring 6 2 d}"
        else
          "1970-01-01";

      buildSha = figcraft-src.rev or "";

      packageArgs = {
        src = figcraft-src;
        inherit craft-fonts buildDate buildSha;
      };

      serverArgs = {
        src = figcraft-src;
        inherit buildSha;
      };

      forAllSystems = f: lib.genAttrs systems (system: f (import nixpkgs { inherit system; }) system);
    in
    {
      packages = forAllSystems (
        pkgs: _:
        let
          figcraft = pkgs.callPackage ./nix/package.nix packageArgs;
          figcraft-server = pkgs.callPackage ./nix/server.nix serverArgs;
        in
        {
          inherit figcraft figcraft-server;
          default = figcraft;
        }
      );

      # `nixpkgs.overlays = [ inputs.figcraft.overlays.default ]` -> `pkgs.figcraft`, `pkgs.figcraft-server`.
      overlays.default = final: _prev: {
        figcraft = final.callPackage ./nix/package.nix packageArgs;
        figcraft-server = final.callPackage ./nix/server.nix serverArgs;
      };

      apps = forAllSystems (
        _: system:
        let
          pkg = self.packages.${system}.figcraft;
          serverPkg = self.packages.${system}.figcraft-server;
        in
        {
          default = {
            type = "app";
            program = lib.getExe pkg;
            meta.description = "FigCraft desktop application";
          };
          figcraft = {
            type = "app";
            program = lib.getExe pkg;
            meta.description = "FigCraft desktop application";
          };
          figcraft-cli = {
            type = "app";
            program = "${pkg}/bin/figcraft-cli";
            meta.description = "FigCraft CLI, headless renderer, and MCP server";
          };
          figcraft-server = {
            type = "app";
            program = lib.getExe serverPkg;
            meta.description = "FigCraft standalone collaboration server";
          };
        }
      );

      devShells = forAllSystems (
        pkgs: _: {
          default = pkgs.mkShell {
            packages = [ pkgs.nixfmt-tree ];
          };
        }
      );

      checks = forAllSystems (
        pkgs: system: {
          figcraft = self.packages.${system}.figcraft;

          formatting = pkgs.runCommand "figcraft-nix-formatting" { nativeBuildInputs = [ pkgs.nixfmt ]; } ''
            nixfmt --check ${./flake.nix} ${./nix/package.nix} ${./nix/server.nix} ${./nix/prune-unused-patches.nix}
            touch $out
          '';
        }
      );

      formatter = forAllSystems (pkgs: _: pkgs.nixfmt-tree);
    };
}
