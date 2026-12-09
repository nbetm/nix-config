# Darwin/macOS specific packages
pkgs: with pkgs; [
  # GNU tool replacements (shadow macOS builtins)
  #
  # coreutils minus stty. XNU sets PENDIN whenever ICANON is turned on. GNU
  # stty's post-write memcmp then always trips, once per command under ble.sh.
  # Let BSD /bin/stty win. GNU's is still at `coreutils --coreutils-prog=stty`.
  (symlinkJoin {
    name = "coreutils-no-stty";
    paths = [ coreutils ];
    postBuild = "rm -f $out/bin/stty";
  })
  findutils
  gawk
  gnugrep
  gnused
  gnutar
  which
  indent

  # Newer versions than macOS ships
  curl
  gnupg
  gzip
  less
  rsync

  (u.docker-sbx.overrideAttrs { doInstallCheck = false; })

  # Containers (via Colima). docker-client wraps compose and buildx as
  # plugins. Unstable keeps it on the same build that u.colima wraps.
  u.colima
  u.docker-client
  u.docker-credential-helpers
  u.incus.client

  # GUI apps
  flameshot
  u.kitty
]
