{
  inputs = {
    nixpkgs.url = "https://flakehub.com/f/NixOS/nixpkgs/0.1";

    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };

    nix-darwin = {
      # nix-darwin は nixpkgs と同じリリース系列を使う。nixpkgs の rolling は
      # 27.05 を指すため、同じ 27.05 系列を指す master ブランチを使う。
      url = "github:nix-darwin/nix-darwin/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-index-database = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    git-hooks = {
      url = "github:cachix/git-hooks.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    agenix = {
      url = "github:ryantm/agenix";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        darwin.follows = "nix-darwin";
        home-manager.follows = "home-manager";
      };
    };

    neovim = {
      url = "github:nix-community/neovim-nightly-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    secure-enclave-key.url = "github:x-ryoppippi/secure-enclave-key";

    llm-agents.url = "github:numtide/llm-agents.nix";

    rex = {
      url = "https://pkgs.superlogical.com/rex/nix/stable.tar.gz";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    pi-swarm = {
      url = "github:huggingface/pi-swarm";
      flake = false;
    };

    noodle = {
      url = "github:poteto/noodle";
      flake = false;
    };

    determinate.url = "https://flakehub.com/f/DeterminateSystems/determinate/3";
  };

  outputs =
    inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [
        inputs.git-hooks.flakeModule
        inputs.treefmt-nix.flakeModule
      ];

      systems = [
        "aarch64-darwin"
        "x86_64-linux"
      ];

      flake = {
        darwinConfigurations = {
          M4MacBookAir = inputs.nix-darwin.lib.darwinSystem {
            modules = [
              ./hosts/M4MacBookAir
              ./modules/darwin
            ];
            specialArgs = {
              inherit inputs;
              isDarwin = true;
            };
          };
        };

        nixosConfigurations = {
          nixos = inputs.nixpkgs.lib.nixosSystem {
            modules = [
              ./hosts/nixos
              ./modules/nixos
            ];
            specialArgs = {
              inherit inputs;
              isDarwin = false;
            };
          };
        };
      };

      perSystem = { config, pkgs, ... }: {
        packages.noodle = pkgs.callPackage ./pkgs/noodle.nix { src = inputs.noodle; };

        devShells.default = pkgs.mkShellNoCC {
          inputsFrom = [ config.pre-commit.devShell ];
        };

        treefmt = {
          projectRootFile = "flake.nix";
          programs = {
            nixfmt.enable = true;
          };
        };

        pre-commit.settings = {
          hooks = {
            actionlint.enable = true;
            deadnix.enable = true;
            statix.enable = true;
            statix.excludes = [
              ".direnv"
            ];
          };
          package = pkgs.prek;
        };
      };
    };
}
