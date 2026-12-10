#!/usr/bin/env bash
# wwan-reset — tiered recovery for mtk_t7xx UL-stall on @MACHINE@.
#
# Escalating ladder (each tier time-bounded; escalate on no recovery):
#   T1  mmcli --reset                  MBIM firmware reset   (softest; needs live MBIM channel)
#   T2  /sys/bus/pci/.../reset         PCI ACPI/bus reset    (driver stays loaded)
#   T3  modprobe -r ; modprobe         driver reload
#   T4  /remove + /rescan              full PCI re-enumeration (last resort)
#
# Recovery = modem enumerates in MM AND no UL-stall lines in the last 5 s.
#
# Success exits 0; all tiers exhausted exits 1.

set -u

PCI_ADDR=@PCI_ADDR@
MODULE=mtk_t7xx
STALL_PATTERN='mtk_t7xx.*(UL add is not ready|Timeout updating UL add|Resource wait complete timed out)'
RECOVER_WAIT=30   # seconds to wait for recovery after each tier
POST_STALL_QUIET=5  # seconds of clean journal to declare recovery

log() { echo "[$(date +%T)] $*"; logger -t wwan-reset -- "$*" 2>/dev/null || true; }

usage() {
    cat <<EOF
Usage: wwan-reset [-y] [--watch] [--tier N] [--max-tier N]

  -y, --yes            Skip confirmation.
  --watch              Tail dmesg after all tiers finish.
  --tier N             Run only tier N (N = 1..4).
  --max-tier N         Escalate up to tier N (default 4).
  -h, --help           This message.

Tiers (tried in order; stop on first recovery):
  T1  mmcli --reset       MBIM firmware reset (softest)
  T2  PCI bus/ACPI reset  driver stays loaded
  T3  module reload       rmmod + modprobe
  T4  PCI remove + rescan full re-enumeration (nuclear)
EOF
}

has_recent_stall() {
    # returns 0 if any stall line appeared in the last \$1 seconds
    journalctl -k --since "${1} seconds ago" --grep="$STALL_PATTERN" \
        --no-pager -q 2>/dev/null | head -1 | grep -q .
}

modem_present() {
    mmcli -L 2>/dev/null | grep -q '/Modem/'
}

wait_recovery() {
    local start=$SECONDS
    while (( SECONDS - start < RECOVER_WAIT )); do
        sleep 3
        if modem_present && ! has_recent_stall "$POST_STALL_QUIET"; then
            log "recovery confirmed after $((SECONDS - start))s"
            return 0
        fi
    done
    log "no recovery within ${RECOVER_WAIT}s"
    return 1
}

tier1_mbim_reset() {
    log "T1: mmcli --reset (MBIM firmware reset)"
    local id
    id=$(mmcli -L 2>/dev/null | grep -oE '/Modem/[0-9]+' | head -1 | awk -F/ '{print $NF}')
    if [[ -z "${id:-}" ]]; then
        log "T1: no modem enumerated — skipping (escalate)"
        return 2
    fi
    if ! timeout 15 mmcli -m "$id" --reset; then
        log "T1: mmcli --reset failed or timed out"
        return 1
    fi
    sleep 5  # firmware reboot window
    wait_recovery
}

tier2_pci_reset() {
    local method
    method=$(cat "/sys/bus/pci/devices/$PCI_ADDR/reset_method" 2>/dev/null || echo "unknown")
    log "T2: PCI reset (method: $method)"
    if ! echo 1 > "/sys/bus/pci/devices/$PCI_ADDR/reset" 2>/dev/null; then
        log "T2: sysfs reset write failed"
        return 1
    fi
    sleep 3
    wait_recovery
}

tier3_module_reload() {
    log "T3: module reload (stop MM, rmmod, modprobe, start MM)"
    systemctl stop ModemManager.service
    if ! modprobe -r "$MODULE"; then
        log "T3: rmmod failed"
        systemctl start ModemManager.service
        return 1
    fi
    sleep 1
    modprobe "$MODULE"
    systemctl start ModemManager.service
    wait_recovery
}

tier4_remove_rescan() {
    log "T4: PCI remove + rescan"
    systemctl stop ModemManager.service
    if ! echo 1 > "/sys/bus/pci/devices/$PCI_ADDR/remove" 2>/dev/null; then
        log "T4: remove failed"
        systemctl start ModemManager.service
        return 1
    fi
    sleep 2
    echo 1 > /sys/bus/pci/rescan
    sleep 3
    systemctl start ModemManager.service
    wait_recovery
}

# --- arg parse ---
YES=0
WATCH=0
START_TIER=1
MAX_TIER=4
while [[ $# -gt 0 ]]; do
    case "$1" in
        -y|--yes) YES=1 ;;
        --watch) WATCH=1 ;;
        --tier) START_TIER="$2"; MAX_TIER="$2"; shift ;;
        --max-tier) MAX_TIER="$2"; shift ;;
        -h|--help) usage; exit 0 ;;
        *) echo "Unknown option: $1" >&2; usage; exit 1 ;;
    esac
    shift
done

if [[ $EUID -ne 0 ]]; then
    exec sudo -E "$0" "$@"
fi

if (( START_TIER < 1 || START_TIER > 4 )) || (( MAX_TIER < START_TIER || MAX_TIER > 4 )); then
    echo "Invalid tier range: $START_TIER..$MAX_TIER" >&2
    exit 1
fi

if [[ $YES -eq 0 ]] && [[ -t 0 ]]; then
    echo "=== Current modem ==="
    mmcli -L 2>/dev/null || echo "(no modem)"
    echo
    echo "=== Recent mtk_t7xx errors (last 5 min) ==="
    journalctl -k --since '5 min ago' --grep="$STALL_PATTERN" --no-pager | tail -5 \
        || echo "(none)"
    echo
    read -rp "Run tiered reset (T${START_TIER}..T${MAX_TIER})? [y/N] " ans
    [[ "$ans" == "y" || "$ans" == "Y" ]] || { echo "Aborted."; exit 0; }
fi

for t in $(seq "$START_TIER" "$MAX_TIER"); do
    case $t in
        1) tier1_mbim_reset ;;
        2) tier2_pci_reset ;;
        3) tier3_module_reload ;;
        4) tier4_remove_rescan ;;
    esac
    rc=$?
    if (( rc == 0 )); then
        log "T$t succeeded — stopping escalation"
        mmcli -L 2>/dev/null || true
        [[ $WATCH -eq 1 ]] && exec journalctl -kf --grep='mtk_t7xx|ModemManager'
        exit 0
    fi
    log "T$t did not recover (rc=$rc) — escalating"
done

log "all tiers exhausted without recovery"
exit 1
