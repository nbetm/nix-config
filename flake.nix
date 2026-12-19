{
  description = "Multi-system NixOS configuration and development tools";

  inputs = {
    # NixOS official package source, using the nixos-26.11 branch here
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.11";
    nixpkgs-unstable.url = "github:nixos/nixpkgs/nixos-unstable";

    # Flake utilities for multi-system support
    flake-utils.url = "github:numtide/flake-utils";

    # nix-darwin for macOS system management
    nix-darwin = {
      url = "github:LnL7/nix-darwin/nix-darwin-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # home-manager
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # plasma-manager
    plasma-manager = {
      url = "github:nix-community/plasma-manager";
      inputs.home-manager.follows = "home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # xremap
    xremap-flake.url = "github:xremap/nix-flake";

    rex = {
      url = "https://pkgs.superlogical.com/rex/nix/preview.tar.gz";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    # ghostty (comment this out to fall back to nixpkgs-unstable)
    # ghostty.url = "github:ghostty-org/ghostty";
  };

  outputs =
    {
      self,
      nixpkgs,
      nixpkgs-unstable,
      flake-utils,
      nix-darwin,
      ...
    }@inputs:
    let
      # Modular package management system
      myLib = {
        # Import package lists from separate files
        basePackages = import ./hosts/shared/packages-base.nix;
        linuxPackages = import ./hosts/shared/packages-linux.nix;
        linuxDesktopPackages = import ./hosts/shared/packages-linux-desktop.nix;
        darwinPackages = import ./hosts/shared/packages-darwin.nix;
      };

      # Shared overlay - cross-platform packages
      sharedOverlay =
        final: prev:
        {
          unstable = import nixpkgs-unstable {
            system = prev.stdenv.hostPlatform.system;
            config.allowUnfree = true;
          };
          # Short alias for unstable packages
          u = final.unstable;
          # Workaround: direnv 2.37.1 in stable fails to build on darwin (cgo linking)
          direnv = final.unstable.direnv;
          # `or` covers both halves of the ghostty toggle: input commented out,
          # and darwin, which upstream ships no nix package for.
          ghostty =
            inputs.ghostty.packages.${prev.stdenv.hostPlatform.system}.default or final.unstable.ghostty;
        }
        // (import ./pkgs/iosevka-n {
          inherit (prev) lib stdenvNoCC fetchurl;
        });
    in
    flake-utils.lib.eachSystem
      [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ]
      (
        system:
        let
          pkgs = import nixpkgs {
            inherit system;
            config.allowUnfree = true;
            overlays = [
              (final: prev: {
                unstable = import nixpkgs-unstable {
                  system = prev.stdenv.hostPlatform.system;
                  config.allowUnfree = true;
                };
                # Short alias for unstable packages
                u = final.unstable;
              })
            ];
          };
        in
        {
          # Dev tools package for non-NixOS systems
          packages.dev-tools = pkgs.buildEnv {
            name = "dev-tools";
            paths = myLib.basePackages pkgs;
            pathsToLink = [
              "/bin"
              "/share/man"
              "/share/info"
            ];
            ignoreCollisions = true;
          };

          # Formatter for `nix fmt`
          formatter = pkgs.nixfmt-tree;
        }
      )
    // {
      # NixOS system configuration
      nixosConfigurations.aura = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        specialArgs = {
          inherit inputs;
          myLib = myLib;
        };
        modules = [
          ./hosts/aura/configuration.nix
          inputs.xremap-flake.nixosModules.default
          inputs.home-manager.nixosModules.home-manager
          {
            nixpkgs.overlays = [ sharedOverlay ];
            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            home-manager.sharedModules = [ inputs.plasma-manager.homeModules.plasma-manager ];
            home-manager.users.nbetm = import ./hosts/shared/home-desktop.nix;
          }
        ];
      };

      # Andromeda - Headless NixOS VM (aarch64-linux)
      nixosConfigurations.andromeda = nixpkgs.lib.nixosSystem {
        system = "aarch64-linux";
        specialArgs = {
          inherit inputs;
          myLib = myLib;
        };
        modules = [
          ./hosts/andromeda/configuration.nix
          inputs.home-manager.nixosModules.home-manager
          {
            nixpkgs.overlays = [ sharedOverlay ];
            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            home-manager.users.nbetm = import ./hosts/shared/home-headless.nix;
          }
        ];
      };

      # Aphrodite - Headless NixOS homelab NAS + media server (x86_64-linux)
      nixosConfigurations.aphrodite = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        specialArgs = {
          inherit inputs;
          myLib = myLib;
        };
        modules = [
          ./hosts/aphrodite/configuration.nix
          inputs.home-manager.nixosModules.home-manager
          {
            nixpkgs.overlays = [ sharedOverlay ];
            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            home-manager.users.nbetm = import ./hosts/shared/home-headless.nix;
          }
        ];
      };

      # Darwin system configuration
      darwinConfigurations.atlas = nix-darwin.lib.darwinSystem {
        system = "aarch64-darwin"; # Change to x86_64-darwin for Intel Macs
        specialArgs = {
          inherit inputs;
          myLib = myLib;
        };
        modules = [
          ./hosts/atlas/configuration.nix
          inputs.home-manager.darwinModules.home-manager
          {
            nixpkgs.overlays = [ sharedOverlay ];
            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            home-manager.users.nbetm = import ./hosts/shared/home-darwin.nix;
          }
        ];
      };
    };
}
