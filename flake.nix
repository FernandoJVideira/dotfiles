{
  description = "Fernando's dotfiles";

  # What this flake depends on. flake.lock records the exact commit of each input.
  # "follows" makes an input use our nixpkgs instead of downloading its own copy.
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-26.11";
    nix-darwin = {
      url = "github:nix-darwin/nix-darwin/nix-darwin-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  # What this flake provides. Only `darwin-rebuild switch` changes the system.
  outputs =
    {
      nixpkgs,
      nix-darwin,
      home-manager,
      ...
    }:
    let
      systems = [
        "aarch64-darwin" # the Mac
        "x86_64-linux" # the Linux desktop
      ];
      # Builds the same output once per system, handing it that system's packages.
      forEachSystem = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
    in
    {
      # `darwin-rebuild switch --flake .#mac`: the whole Mac, system and home folder together.
      darwinConfigurations.mac = nix-darwin.lib.darwinSystem {
        modules = [
          ./nix/mac.nix
          home-manager.darwinModules.home-manager
          {
            home-manager.useGlobalPkgs = true; # one nixpkgs for both
            home-manager.users.fvideira = ./nix/home.nix;
          }
        ];
      };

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
