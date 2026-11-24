Checks are selected through `.ci/ccid.toml` and run by the pinned shared ccid runner on a trusted worker.

The default selection is `rust,package`.

Additional coverage limits:

- Retain rustfmt/clippy/test plus package build alongside Nix module/VM checks.

Hosted Actions keeps the full portable workflow available for manual fallback.
