_: {
  imports = [
    ./options.nix
    ./agenix.nix
    ./agent-browser.nix
    ./editor.nix
    ./locale.nix
    ./programs.nix
    ./bash.nix
  ];

  home.stateVersion = "26.11";
}
