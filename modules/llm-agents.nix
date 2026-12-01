{ pkgs, ... }:
{
  # home/linux/grok-leader.nix も同じパッケージを参照するため、overlay で
  # pkgs.grok-unified として公開する。
  nixpkgs.overlays = [
    (_final: prev: {
      grok-unified = prev.callPackage ../pkgs/grok-unified { };
    })
  ];

  environment.systemPackages = [
    pkgs.skills
    pkgs.grok-unified
  ];
}
