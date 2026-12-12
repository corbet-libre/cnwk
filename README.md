# cnwk

<!-- ccid:security:begin (rendered by ccid render; do not edit by hand) -->
**Security and dependencies:** watched by Renovate (with OSV vulnerability alerts); an update is merged only when its tests pass. See the [security policy](SECURITY.md).
<!-- ccid:security:end -->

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

## Releases

Each release is two static Linux binaries, `nixnetd-v<version>-x86_64-unknown-linux-musl` and
`nixnetctl-v<version>-x86_64-unknown-linux-musl`, with a `SHA256SUMS` file, on the forge's release page. They need no
libraries at run time: download them, compare the checksums, and run them (`nixnetd --version` and `nixnetctl --version`
name the release). A release is built from the tagged commit by `.ci/release-build.sh`, only when one is dispatched.

Licence: MIT OR Apache-2.0 (LICENSE-MIT, LICENSE-APACHE).
