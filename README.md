# figcraft.nix

Nix flake packaging [FigCraft](https://github.com/storytold/figcraft) (part of the [ArtCraft](https://getartcraft.com/apps/figcraft) suite) — an open-source, pure-Rust interface design and prototyping tool.

## Provided Outputs

- `packages.<system>.figcraft` (and `default`): Desktop GUI (`figcraft`) + CLI / headless renderer / MCP server (`figcraft-cli`), with embedded fonts (`craft-fonts`), desktop entry, MIME definitions, hicolor icons, and AppStream metadata.
- `packages.<system>.figcraft-server`: Optional standalone headless collaboration server (`figcraft-server`).
- `overlays.default`: Exposes `pkgs.figcraft` and `pkgs.figcraft-server`.
- `apps.<system>.{default,figcraft,figcraft-cli,figcraft-server}`

## Usage

### Run or build directly

```bash
# Run the desktop app
nix run .

# Run the CLI
nix run .#figcraft-cli -- --help

# Build the default package (figcraft + figcraft-cli)
nix build

# Build the optional collaboration server
nix build .#figcraft-server
```

### Add to a NixOS / Home Manager flake

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    figcraft = {
      url = "github:<owner>/figcraft.nix";
      # Optional: reuse your nixpkgs if it provides rustc >= 1.95
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };
}
```

Then install `inputs.figcraft.packages.${pkgs.stdenv.hostPlatform.system}.figcraft` (or apply `inputs.figcraft.overlays.default` and use `pkgs.figcraft` / `pkgs.figcraft-server`).

### Linux desktop notes

FigCraft runs natively on Wayland and falls back to X11/XWayland. Native file dialogs use `xdg-desktop-portal`, so make sure a portal backend (e.g. `xdg-desktop-portal-gnome` or `xdg-desktop-portal-gtk`) is enabled in your session.

## Updating Upstream

1. Bump the tag in `inputs.figcraft-src.url` inside `flake.nix`.
2. If upstream's `.github/workflows/release.yml` updated `craft-fonts-ref`, update `inputs.craft-fonts.url` to match.
3. Refresh `flake.lock`:
   ```bash
   nix flake update
   ```
