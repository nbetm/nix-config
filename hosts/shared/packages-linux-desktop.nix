# Linux Desktop packages - GUI applications and desktop-specific tools
pkgs: with pkgs; [
  # Terminals
  ghostty
  kitty

  # Browsers
  (chromium.override {
    enableWideVine = true;
    commandLineArgs = [
      "--enable-features=AcceleratedVideoEncoder"
      "--ignore-gpu-blocklist"
      "--enable-zero-copy"
    ];
  })

  # Vivaldi:
  #  - kwallet6 for browser-internal secrets
  #  - Qt wrap for Plasma 6 stability
  #  - Disable Chromium's wp_color_manager_v1 on KWin (fixes washed-out colors)
  #    https://issues.chromium.org/issues/446254087
  #    https://issues.chromium.org/issues/476172415
  (
    (vivaldi.override {
      commandLineArgs = "--password-store=kwallet6 --disable-features=WaylandWpColorManagerV1";
    }).overrideAttrs
      (oldAttrs: {
        dontWrapQtApps = false;
        dontPatchELF = true;
        nativeBuildInputs = oldAttrs.nativeBuildInputs ++ [ pkgs.kdePackages.wrapQtAppsHook ];
      })
  )
  vivaldi-ffmpeg-codecs

  # Communication
  signal-desktop
  zoom-us

  # Media
  haruna
  spotify

  # Password management
  keepassxc
  (writeShellScriptBin "keepassxc-proxy-clean" ''
    exec env -u LD_LIBRARY_PATH -u LD_PRELOAD ${keepassxc}/bin/keepassxc-proxy "$@"
  '')
  u.enpass
  proton-authenticator
  proton-pass

  # System
  kdePackages.francis
  kdePackages.partitionmanager
  kdiff3
  meld
  wl-clipboard
  xdg-utils

  # Icons
  papirus-icon-theme

  # Themes
  kdePackages.oxygen

  # Notes
  obsidian
]
