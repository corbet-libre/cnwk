# SPDX-License-Identifier: MIT OR Apache-2.0
# The nixnetd + nixnetctl build. Called by this flake's `packages` output and by nixnet's modules/core.nix (`nixnet.package` default) with the
# host's own pkgs, so there is exactly one place this derivation is defined.
{ lib, rustPlatform }:

rustPlatform.buildRustPackage {
  pname = "nixnet";
  version = "0.1.0";

  # Only the Rust sources enter the build: an edit to a document, a workflow or a Nix file of this repository never rebuilds the daemon.
  src = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions [
      ./src
      ./tests
      ./Cargo.toml
      ./Cargo.lock
    ];
  };

  # Cargo.lock is committed so this builds fully offline and reproducibly: importCargoLock derives its own fixed-output fetch hash straight
  # from the lockfile, no separate vendorHash/cargoHash to keep in sync. Re-run `cargo build` (or `cargo generate-lockfile`) after any
  # dependency bump to refresh it.
  cargoLock.lockFile = ./Cargo.lock;

  # One crate, two [[bin]] targets (nixnetd, nixnetctl) over one shared library crate. buildRustPackage's default checkPhase runs `cargo test`,
  # which exercises every unit test (in src/**) and integration test (tests/*.rs): build everything, test everything, install the two binaries.
  meta = {
    description = "Provider-agnostic transport failover daemon: peer address publish + uplink route-metric publish, health-checked, hysteresis-damped";
    homepage = "https://forge.corbet.ch/corbet-libre/cnwk";
    license = with lib.licenses; [
      mit
      asl20
    ];
    mainProgram = "nixnetd";
    platforms = lib.platforms.linux;
  };
}
