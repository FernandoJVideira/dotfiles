{
  description = "Fernando's dotfiles";

  # What this flake depends on. flake.lock records the exact commit of each input.
  # "follows" makes an input use our nixpkgs instead of downloading its own copy.
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-26.11";
    # Newer packages, for the few that the stable release has too old.
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    nix-darwin = {
      url = "github:nix-darwin/nix-darwin/nix-darwin-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Homebrew itself, at the version nix-homebrew was tested with.
    nix-homebrew.url = "github:zhaofengli/nix-homebrew";
    # Source for the Linux runtime and the cross-platform skein-core command.
    skein = {
      url = "github:FernandoJVideira/skein";
      flake = false;
    };
  };

  # What this flake provides. Only `darwin-rebuild switch` changes the system.
  outputs =
    {
      nixpkgs,
      nixpkgs-unstable,
      nix-darwin,
      home-manager,
      nix-homebrew,
      skein,
      ...
    }:
    let
      systems = [
        "aarch64-darwin" # the Mac
        "x86_64-linux" # the Linux desktop
      ];
      # Builds the same output once per system, handing it that system's packages.
      forEachSystem = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
      # SkeinOS without a host, which adds its hardware module, disks and boot loader.
      skeinos = {
        imports = [
          { nixpkgs.overlays = [ ((import ./nix/agents.nix).overlay nixpkgs-unstable) ]; }
          ./nix/skeinos/base.nix
          ./nix/skeinos/user.nix
          ./nix/skeinos/profile.nix
          home-manager.nixosModules.home-manager
          (import ./nix/skeinos/desktop.nix { inherit skein; })
        ];
      };
      vm = nixpkgs.lib.nixosSystem {
        modules = [
          ./nix/hosts/vm.nix
          skeinos
        ];
      };

      withProfile = profile: vm.extendModules { modules = [ { skein.profile = profile; } ]; };
      withAI = system: system.extendModules { modules = [ { skein.ai.enable = true; } ]; };
      gaming = withProfile "gaming";
      work = withProfile "work-development";
      hybrid = withProfile "hybrid";
    in
    {
      nixosModules.default = skeinos;

      nixosConfigurations = {
        inherit vm;
        vm-ai = withAI vm;
        vm-gaming = gaming;
        vm-gaming-ai = withAI gaming;
        vm-work = work;
        vm-work-ai = withAI work;
        vm-hybrid = hybrid;
        vm-hybrid-ai = withAI hybrid;
      };

      # `darwin-rebuild switch --flake .#mac`: the whole Mac, system and home folder together.
      darwinConfigurations.mac = nix-darwin.lib.darwinSystem {
        modules = [
          ./nix/mac.nix
          ./nix/hosts/mac.nix
          {
            # An overlay replaces or adds packages inside `pkgs`. The stable release's versions of the first two are old.
            nixpkgs.overlays = [
              ((import ./nix/agents.nix).overlay nixpkgs-unstable)
              (final: prev: {
                inherit (nixpkgs-unstable.legacyPackages.aarch64-darwin) mole-cleaner proton-pass-cli;
                skein-core = final.callPackage "${skein}/core/package.nix" { };
              })
            ];
          }
          nix-homebrew.darwinModules.nix-homebrew
          home-manager.darwinModules.home-manager
          {
            home-manager.useGlobalPkgs = true; # one nixpkgs for both
            home-manager.users.fvideira = ./nix/home.nix;
          }
        ];
      };

      # `nix build .#brain`: the `brain` command alone, on either system. `.#skein-core` is the same for `skein-core`.
      packages = forEachSystem (pkgs: {
        brain = pkgs.callPackage ./nix/brain.nix { };
        skein-core = import ./nix/skein-core.nix { inherit pkgs skein; };
      });

      # `nix develop`: a temporary shell with these tools; `exit` leaves it.
      devShells = forEachSystem (pkgs: {
        default = pkgs.mkShell {
          packages = [
            pkgs.git
            pkgs.nixfmt
            pkgs.jq
          ];
        };
      });

      # `nix fmt`: formats every .nix file in the repo.
      formatter = forEachSystem (pkgs: pkgs.nixfmt-tree);
    };
}
