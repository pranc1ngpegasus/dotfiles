{ config, lib, ... }:
let
  identityFile = lib.optionalAttrs (config.my.ssh.identityFile != null) {
    IdentityFile = config.my.ssh.identityFile;
  };
in
{
  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;
    settings = {
      "github.com" = {
        HostName = "github.com";
        User = "git";
        IdentitiesOnly = true;
      }
      // identityFile;
      "nixos.local" = {
        IdentitiesOnly = true;
        ServerAliveInterval = 60;
        ServerAliveCountMax = 3;
      }
      // identityFile;
    };
  };
}
