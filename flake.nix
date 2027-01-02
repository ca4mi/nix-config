{
  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.05";
    nixpkgs-unstable.url = "github:nixos/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    agenix = {
      url = "github:ryantm/agenix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    secrets = {
      url = "git+ssh://git@github.com/ca4mi/secrets.git";
      flake = false;
    };

    nix-office = {
      url = "git+ssh://git@github.com/ca4mi/nix-office.git";
      flake = false;
    };

    ps2-sync = {
      url = "git+ssh://git@github.com/ca4mi/ps2-sync.git?ref=rust";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = {
    self,
    nixpkgs,
    home-manager,
    ...
  } @ inputs: let
    inherit (self) outputs;

    supportedSystems = [
      "x86_64-linux"
    ];
    forAllSystems = nixpkgs.lib.genAttrs supportedSystems;

  in {
    # sudo nixos-rebuild switch --flake "git+file:.#asahina"
    nixosConfigurations = {
      asahina = nixpkgs.lib.nixosSystem {
        specialArgs = {inherit inputs outputs;};
        modules = [
          ./nixos/asahina/configuration.nix
          ./nixos/_common
          inputs.agenix.nixosModules.default
          "${inputs.nix-office}/nixos/default.nix"
          {
            nixpkgs.overlays = [
              (import ./pkgs/keyboard-layouts)
              (import ./pkgs/kwin-per-screen-zoom)
            ];
          }
        ];
      };

      # Android Terminal VM on the Pixel 7a (aarch64), builds on the phone itself:
      # nixos-rebuild switch --flake "git+file:.#taniguchi" --target-host droid@taniguchi --build-host droid@taniguchi --sudo
      taniguchi = nixpkgs.lib.nixosSystem {
        specialArgs = {inherit inputs outputs;};
        modules = [ ./nixos/taniguchi/configuration.nix ];
      };
    };

    # home-manager switch --flake "git+file:.#ca4mi@asahina"
    homeConfigurations = {
      "ca4mi@asahina" = home-manager.lib.homeManagerConfiguration {
        pkgs = nixpkgs.legacyPackages.x86_64-linux;
        extraSpecialArgs = {inherit inputs outputs;};
        modules = [
          inputs.agenix.homeManagerModules.default
          ./users/ca4mi/home.nix
          "${inputs.nix-office}/home.nix"
          "${inputs.nix-office}/claude-me.nix"
        ];
      };
    };
  };
}
