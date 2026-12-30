{ inputs, pkgs, ... }:
{
  home.packages = [
    (pkgs.callPackage ../../pkgs/noodle.nix { src = inputs.noodle; })
  ];
}
