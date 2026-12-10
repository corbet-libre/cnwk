#!/usr/bin/env bash
# wwan-watchdog — tail kernel log for mtk_t7xx UL stalls and auto-reset.
#
# Triggers:
#   immediate — "Timeout updating UL add"        (the initial ring desync)
#   threshold — THRESHOLD "UL add is not ready"  in WINDOW seconds
# COOLDOWN avoids flapping if the reset itself didn't recover the modem.
#
# No WiFi gate (removed @GATE_REMOVED@). It skipped every reset while any WiFi was connected, on the idea that
# WWAN is then off the critical path. It is not any more: at home the modem carries the laptop's internet
# traffic (nixnet ranks it above the home Wi-Fi, @NIXNET_CONFIG@), and everywhere else it is
# nixnetd's probed standby. A stalled modem is a dead standby, and with the gate it stayed stalled for as
# long as WiFi was up. nixnetd already moves traffic off a stalled modem on its probe; this resets it.

PATTERN='mtk_t7xx.*(UL add is not ready|Timeout updating UL add|Resource wait complete timed out)'
IMMEDIATE='Timeout updating UL add'
THRESHOLD=3
WINDOW=60
COOLDOWN=300
RESET_CMD=/usr/local/bin/wwan-reset

declare -a HITS=()
LAST_RESET=0

log() { logger -t wwan-watchdog -- "$*"; echo "[$(date +%T)] $*"; }

try_reset() {
    local reason=$1 now=$2
    if (( now - LAST_RESET < COOLDOWN )); then
        local left=$(( COOLDOWN - (now - LAST_RESET) ))
        log "stall ($reason) — cooldown ${left}s left, skipping"
        return
    fi
    log "stall ($reason) — running $RESET_CMD"
    if "$RESET_CMD" -y; then
        log "reset completed"
    else
        log "reset returned non-zero (continuing)"
    fi
    LAST_RESET=$now
    HITS=()
}

log "started (threshold=$THRESHOLD in ${WINDOW}s, cooldown=${COOLDOWN}s)"

while IFS= read -r line; do
    now=$(date +%s)

    if [[ "$line" == *"$IMMEDIATE"* ]]; then
        try_reset "timeout-ul-add" "$now"
        continue
    fi

    pruned=()
    for t in "${HITS[@]}"; do
        (( t > now - WINDOW )) && pruned+=("$t")
    done
    pruned+=("$now")
    HITS=("${pruned[@]}")

    if (( ${#HITS[@]} >= THRESHOLD )); then
        try_reset "${#HITS[@]}-hits-in-${WINDOW}s" "$now"
    fi
done < <(journalctl -kf -o cat --grep="$PATTERN")
