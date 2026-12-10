#!/usr/bin/env bash
# Render the two scripts with example values and check them: every placeholder must be one this
# test knows, none may survive rendering, and each rendered script must parse as bash.
set -euo pipefail

here=$(cd -- "$(dirname -- "$0")" && pwd)
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT

known='@MACHINE@ @PCI_ADDR@ @GATE_REMOVED@ @NIXNET_CONFIG@'

render() {
  sed \
    -e 's|@MACHINE@|the example laptop|g' \
    -e 's|@PCI_ADDR@|0000:00:00.0|g' \
    -e 's|@GATE_REMOVED@|an earlier release|g' \
    -e 's|@NIXNET_CONFIG@|the nixnet configuration|g' \
    "$1" > "$2"
}

for script in wwan-reset.sh wwan-watchdog.sh; do
  found=$(grep -o '@[A-Z_]*@' "$here/$script" | sort -u || true)
  for placeholder in $found; do
    case " $known " in
      *" $placeholder "*) ;;
      *) echo "FAIL: $script uses the unknown placeholder $placeholder" >&2; exit 1 ;;
    esac
  done
  render "$here/$script" "$work/$script"
  if grep -q '@[A-Z_]*@' "$work/$script"; then
    echo "FAIL: $script still has a placeholder after rendering" >&2
    exit 1
  fi
  bash -n "$work/$script"
done

# The watchdog calls the reset script by the name it is installed under.
grep -q '^RESET_CMD=/usr/local/bin/wwan-reset$' "$here/wwan-watchdog.sh"

echo WWAN_SCRIPTS_TEST_OK
