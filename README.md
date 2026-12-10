# cnwk

The code of **nixnet**: `nixnetd`, the resident transport failover daemon (peer address publish and uplink route-metric publish, health-checked,
hysteresis-damped), and `nixnetctl`, its status CLI. Rust, one crate with a shared library and two binaries.

The NixOS and system-manager modules that declare and run it, the checks, the behaviour contract and the documentation live in
[nixnet-corbet-ch](https://forge.corbet.ch/corbet-nix/nixnet-corbet-ch), which takes this repository as the flake input `cnwk`. The crate and the
binaries keep their names.

```
nix build .#nixnet      # builds both binaries and runs every test
cargo test
```

Only `src/`, `tests/`, `Cargo.toml` and `Cargo.lock` enter the build (a source fileset), so a change to a document or a workflow never rebuilds the daemon.

[contrib/wwan](contrib/wwan) holds the recovery scripts for a stalling `mtk_t7xx` cellular modem (tiered reset and a kernel-log watchdog) with their test; they are not part of the build.

Licence: MIT OR Apache-2.0 (LICENSE-MIT, LICENSE-APACHE).
