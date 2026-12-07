_: {
  imports = [
    ../base
    ./docker.nix
    ./grok-leader.nix
    ./rex.nix
  ];

  my = {
    git.signingKey = "~/.ssh/id_ed25519";
  };
}
