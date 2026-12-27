{ config, ... }:

let
  user = config.system.primaryUser;
  home = config.users.users.${user}.home;
  log = "${home}/Library/Logs/seton-sync.log";
in
{
  launchd.user.agents.seton-sync.serviceConfig = {
    ProgramArguments = [
      "${home}/.local/bin/seton"
      "sync"
    ];
    StartCalendarInterval = map (minute: { Minute = minute; }) [
      0
      15
      30
      45
    ];
    RunAtLoad = true;
    ProcessType = "Background";
    EnvironmentVariables = {
      PATH = "/run/current-system/sw/bin:/usr/bin:/bin";
      SSH_AUTH_SOCK = "";
    };
    StandardOutPath = log;
    StandardErrorPath = log;
  };

  environment.etc."newsyslog.d/seton-sync.conf".text = ''
    ${log} ${user}:staff 644 3 1024 * NZ
  '';
}
