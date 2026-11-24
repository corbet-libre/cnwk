# SPDX-License-Identifier: MIT OR Apache-2.0
{
  description = "cnwk: the nixnet transport failover daemon (nixnetd, nixnetctl). The code of nixnet; its NixOS and system-manager modules live in nixnet-corbet-ch.";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { self, nixpkgs }:
    let
      lib = nixpkgs.lib;
      supportedSystems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAllSystems = lib.genAttrs supportedSystems;
      pkgsFor = system: import nixpkgs { inherit system; };
    in
    {
      packages = forAllSystems (system: rec {
        nixnet = (pkgsFor system).callPackage ./package.nix { };
        default = nixnet;
      });
      # the same build as a function, for the NixOS and system-manager modules of nixnet: they call it with the HOST's own pkgs
      lib.package = ./package.nix;

      # the build runs `cargo test` (every unit and integration test), so building the package is the test
      checks = forAllSystems (system: {
        package = self.packages.${system}.nixnet;
      });
    };
}
