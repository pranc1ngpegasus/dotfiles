{ pkgs, ... }:
{
  home = {
    packages = with pkgs; [
      awscli2
      btop
      fh
      gh
      ghq
      jq
      lazygit
      mmv-go
      mosh
      ripgrep
    ];
  };
}
