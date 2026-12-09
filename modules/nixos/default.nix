{
  imports = [
    ../common.nix
    ../environment.nix
    ../fonts.nix
    ../home-manager.nix
    ../llm-agents.nix
    ../neovim-overlay.nix
    ./boot.nix
    ./determinate.nix
    ./docker.nix
    ./networking.nix
    ./nix.nix
    ./openssh.nix
    ./zram.nix
  ];
}
