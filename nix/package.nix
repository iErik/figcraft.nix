# FigCraft — the desktop app (`figcraft`) and CLI/MCP server (`figcraft-cli`), built from
# https://github.com/storytold/figcraft.
#
# Desktop sessions: opens natively on Wayland and falls back to X11/XWayland. File dialogs use
# xdg-desktop-portal, so ensure a portal backend is enabled in your session (e.g.
# xdg-desktop-portal-gnome or xdg-desktop-portal-gtk).
{
  lib,
  stdenv,
  rustPlatform,
  pkg-config,
  makeWrapper,
  # Windowing/GPU libraries needed at build time and dlopen'd at run time (see `runtimeLibs`).
  wayland,
  wayland-scanner,
  libxkbcommon,
  libx11,
  libxcb,
  libxcursor,
  libxi,
  libxrandr,
  vulkan-loader,
  libglvnd,
  # rfd opens libdbus-1 at run time to reach the xdg-desktop-portal file chooser.
  dbus,
  # Validates the installed desktop entry and AppStream metadata.
  desktop-file-utils,
  appstream,
  # Adds /run/opengl-driver/lib to RPATH so wgpu locates Vulkan/GL drivers on NixOS.
  autoAddDriverRunpath ? null,
  # Upstream storytold/figcraft source tree.
  src,
  # storytold/craft-fonts checkout (flake input). `null` builds without embedded fonts.
  craft-fonts ? null,
  # Release date for AppStream metadata (YYYY-MM-DD).
  buildDate ? "1970-01-01",
  # Upstream git commit SHA baked into the binary via FIGCRAFT_BUILD_SHA.
  buildSha ? "",
}:

let
  version = (builtins.fromTOML (builtins.readFile "${src}/Cargo.toml")).workspace.package.version;

  isLinux = stdenv.hostPlatform.isLinux;

  # AppStream ID, desktop file name, and hicolor icon name.
  appId = "ai.storyteller.figcraft";

  # Libraries dlopen'd at runtime by winit (Wayland/X11/xkbcommon), wgpu (Vulkan/EGL), and rfd
  # (D-Bus portal). Wrapped into LD_LIBRARY_PATH below.
  runtimeLibs = lib.optionals isLinux [
    libxkbcommon
    wayland
    libx11
    libxcb
    libxcursor
    libxi
    libxrandr
    vulkan-loader
    libglvnd
    dbus
  ];

  binaries = [
    "figcraft"
    "figcraft-cli"
  ];

  cargoSetup = import ./prune-unused-patches.nix { inherit lib src; };
in
rustPlatform.buildRustPackage {
  pname = "figcraft";
  inherit version src;

  inherit (cargoSetup) cargoLock postPatch;

  cargoBuildFlags = [
    "--locked"
    "-p"
    "figcraft"
    "-p"
    "figcraft-cli"
  ];

  # Upstream test suite requires corpora/GPU unavailable in the Nix sandbox.
  doCheck = false;

  strictDeps = true;

  nativeBuildInputs = [
    pkg-config
  ]
  ++ lib.optionals isLinux [
    makeWrapper
    wayland-scanner
    desktop-file-utils
    appstream
  ]
  ++ lib.optionals (isLinux && autoAddDriverRunpath != null) [ autoAddDriverRunpath ];

  buildInputs = lib.optionals isLinux [
    wayland
    libxkbcommon
    libx11
    libxcb
    libxcursor
    libxi
    libxrandr
  ];

  env = {
    FIGCRAFT_BUILD_SHA = buildSha;
  }
  // lib.optionalAttrs (craft-fonts != null) {
    CRAFT_FONTS_DIR = toString craft-fonts;
    # Fail the build rather than silently shipping without embedded fonts.
    CRAFT_FONTS_REQUIRED = "1";
  };

  postInstall = ''
    # Desktop integration matching upstream packaging/linux/package.sh.
    install -Dm644 packaging/linux/${appId}.desktop $out/share/applications/${appId}.desktop
    install -Dm644 packaging/linux/${appId}.mime.xml $out/share/mime/packages/${appId}.xml
    mkdir -p $out/share/icons
    cp -r --no-preserve=mode assets/app-icon/hicolor $out/share/icons/
    install -d $out/share/metainfo
    substitute packaging/linux/${appId}.metainfo.xml.in \
      $out/share/metainfo/${appId}.metainfo.xml \
      --subst-var-by VERSION ${version} \
      --subst-var-by DATE ${buildDate}

    # Documentation and licenses.
    doc=$out/share/doc/figcraft
    for f in README.md LICENSE-MIT LICENSE-APACHE NOTICE ATTRIBUTION.md; do
      if [ -f "$f" ]; then install -Dm644 "$f" "$doc/$(basename "$f")"; fi
    done
  ''
  + lib.optionalString (craft-fonts != null) ''
    for lic in ${toString craft-fonts}/fonts/*/OFL.txt; do
      if [ -f "$lic" ]; then
        install -Dm644 "$lic" "$doc/OFL-$(basename "$(dirname "$lic")").txt"
      fi
    done
  ''
  + lib.optionalString isLinux ''
    desktop-file-validate $out/share/applications/${appId}.desktop
    XDG_CACHE_HOME=$TMPDIR/.cache appstreamcli validate --no-net \
      $out/share/metainfo/${appId}.metainfo.xml

    for bin in ${lib.concatStringsSep " " (map (b: "$out/bin/" + b) binaries)}; do
      wrapProgram "$bin" --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath runtimeLibs}"
    done
  '';

  passthru = {
    inherit runtimeLibs;
  };

  meta = {
    description = "Open-source interface design and prototyping application in pure Rust";
    longDescription = ''
      FigCraft is a local-first, native interface design and prototyping tool from the ArtCraft
      suite: frames, vector networks, auto layout, components and variants, styles and variables,
      prototyping, and live collaboration. Ships with figcraft-cli for headless rendering,
      scripted commands, and MCP server integration.
    '';
    homepage = "https://getartcraft.com/apps/figcraft";
    license = with lib.licenses; [
      mit
      asl20
    ];
    sourceProvenance = with lib.sourceTypes; [ fromSource ];
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
    mainProgram = "figcraft";
  };
}
