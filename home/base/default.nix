_: {
  imports = [
    ./options.nix
    ./agenix.nix
    ./agent-browser.nix
    ./editor.nix
    ./locale.nix
    ./noodle.nix
    ./pi-swarm.nix
    ./programs.nix
    ./bash.nix
  ];

  home.stateVersion = "26.11";
}
