Checks are declared in `.ci/ccid.toml` and run by the shared ccid runner on a trusted worker:
`rust` (rustfmt, clippy, the tests) and `wwan` (the template check of the wwan scripts).

A release is cut by dispatching the `release` workflow on main. It builds the two binaries
(`nixnetd`, `nixnetctl`) as static x86_64 Linux executables and publishes them with `SHA256SUMS`
on the forge (see "Releases" in the README).
