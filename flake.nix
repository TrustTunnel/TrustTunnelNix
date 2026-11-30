{
  description = "Nix packages and NixOS modules for the TrustTunnel VPN protocol";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    nixpkgs-26-05.url = "github:NixOS/nixpkgs/nixos-26.05";
  };

  outputs =
    {
      self,
      nixpkgs,
      nixpkgs-26-05,
      ...
    }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];

      forAllSystems = nixpkgs.lib.genAttrs systems;

      # The default package set uses 26.11. Nixpkgs 26.11 dropped
      # x86_64-darwin, so that system uses the 26.05 input instead.
      pkgsFor =
        system:
        if system == "x86_64-darwin" then
          nixpkgs-26-05.legacyPackages.${system}
        else
          nixpkgs.legacyPackages.${system};

      # The lib must come from the same input as the packages. The nixpkgs
      # flake adds `nixosSystem` to its lib, and each release must evaluate
      # its own platforms.
      libFor = system: if system == "x86_64-darwin" then nixpkgs-26-05.lib else nixpkgs.lib;
    in
    {
      packages = forAllSystems (
        system:
        let
          pkgs = pkgsFor system;
        in
        {
          trusttunnel-endpoint = pkgs.callPackage ./pkgs/trusttunnel-endpoint.nix { };
          trusttunnel-client = pkgs.callPackage ./pkgs/trusttunnel-client.nix { };
          default = self.packages.${system}.trusttunnel-endpoint;
        }
      );

      # The complete 26.05 package set. Use this output to build against
      # 26.05 on every system. The packages are not part of `nix flake check`.
      legacyPackages = forAllSystems (
        system:
        let
          pkgs = nixpkgs-26-05.legacyPackages.${system};
        in
        {
          trusttunnel-endpoint = pkgs.callPackage ./pkgs/trusttunnel-endpoint.nix { };
          trusttunnel-client = pkgs.callPackage ./pkgs/trusttunnel-client.nix { };
          default = self.legacyPackages.${system}.trusttunnel-endpoint;
        }
      );

      overlays.default = final: _prev: {
        trusttunnel-endpoint = final.callPackage ./pkgs/trusttunnel-endpoint.nix { };
        trusttunnel-client = final.callPackage ./pkgs/trusttunnel-client.nix { };
      };

      nixosModules = {
        endpoint =
          { ... }:
          {
            imports = [ ./modules/endpoint.nix ];
            nixpkgs.overlays = [ self.overlays.default ];
          };

        client =
          { ... }:
          {
            imports = [ ./modules/client.nix ];
            nixpkgs.overlays = [ self.overlays.default ];
          };

        default =
          { ... }:
          {
            imports = [
              ./modules/endpoint.nix
              ./modules/client.nix
            ];
            nixpkgs.overlays = [ self.overlays.default ];
          };
      };

      formatter = forAllSystems (system: (pkgsFor system).nixfmt);

      checks = forAllSystems (
        system:
        let
          pkgs = pkgsFor system;
          lib = libFor system;
        in
        {
          inherit (self.packages.${system}) trusttunnel-endpoint trusttunnel-client;
          config-coverage = pkgs.callPackage ./checks/config-coverage.nix {
            inherit lib;
            inherit (self.packages.${system}) trusttunnel-endpoint trusttunnel-client;
            endpointModule = ./modules/endpoint.nix;
            clientModule = ./modules/client.nix;
          };
          module-eval = pkgs.callPackage ./checks/module-eval.nix {
            inherit lib;
            inherit (self) nixosModules;
          };
        }
        // pkgs.lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
          endpoint-vm = pkgs.callPackage ./tests/endpoint.nix {
            inherit (self.packages.${system}) trusttunnel-endpoint;
            endpointModule = ./modules/endpoint.nix;
          };
          endpoint-socks5-vm = pkgs.callPackage ./tests/endpoint-socks5.nix {
            inherit (self.packages.${system}) trusttunnel-endpoint;
            endpointModule = ./modules/endpoint.nix;
          };
          client-vm = pkgs.callPackage ./tests/client.nix {
            inherit (self.packages.${system}) trusttunnel-endpoint trusttunnel-client;
            endpointModule = ./modules/endpoint.nix;
            clientModule = ./modules/client.nix;
          };
        }
      );
    };
}
