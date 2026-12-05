{
  inputs,
  lib,
  pkgs,
  ...
}:
let
  rex = inputs.rex.packages.${pkgs.stdenv.hostPlatform.system}.rex;
in
{
  environment.systemPackages = [ rex ];

  users.users.nbetm.linger = true;

  systemd.user.services.rex = {
    description = "Rex Server";
    after = [ "network-online.target" ];
    wantedBy = [ "default.target" ];
    environment = {
      GODEBUG = "";
      REX_CGROUP_DELEGATED = "1";
      SSH_AUTH_SOCK = "%t/ssh-agent";
      TERMINFO_DIRS = "${rex}/share/terminfo:";
    };
    serviceConfig = {
      Type = "notify";
      NotifyAccess = "main";
      ExecStart = "${lib.getExe rex} server run --log-format text";
      Restart = "on-failure";
      RestartSec = "5s";
      KillMode = "mixed";
      OOMPolicy = "continue";
      OOMScoreAdjust = 0;
      Delegate = true;
      DelegateSubgroup = "server";
    };
  };
}
