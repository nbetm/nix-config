{
  config,
  inputs,
  pkgs,
  ...
}:
{
  imports = [ inputs.rex.nixosModules.default ];

  services.rex.loginServer = {
    enable = true;
    accounts.nbetm.principals = [ "tailscale:*" ];
    tailscaleServe.enable = true;
  };

  environment.etc."rex/pam-environment".text = ''
    SSH_AUTH_SOCK DEFAULT=/run/user/1000/ssh-agent
  '';

  security.pam.services.rex-login-server.rules.session.rex-agent = {
    order = config.security.pam.services.rex-login-server.rules.session.env.order + 1;
    control = "required";
    modulePath = "${pkgs.pam}/lib/security/pam_env.so";
    settings = {
      conffile = "/etc/rex/pam-environment";
      readenv = 0;
    };
  };
}
