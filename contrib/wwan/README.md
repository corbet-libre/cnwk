# contrib/wwan

Recovery tooling for a cellular modem on the `mtk_t7xx` PCIe driver, whose uplink ring can stall
(`UL add is not ready`, `Timeout updating UL add`). `nixnetd` already moves traffic off a stalled
modem when its probe fails; these two scripts bring the modem itself back.

| File | Use |
|---|---|
| `wwan-reset.sh` | Tiered recovery, softest first, each tier time-bounded: T1 `mmcli --reset` (MBIM firmware reset), T2 PCI reset through sysfs, T3 driver reload with ModemManager stopped, T4 PCI remove and rescan. Recovery means the modem enumerates in ModemManager and the kernel log has been free of stall lines for a few seconds. Options: `-y`, `--watch`, `--tier N`, `--max-tier N`. Runs as root (re-executes itself through `sudo`). |
| `wwan-watchdog.sh` | Follows the kernel log; one `Timeout updating UL add` line, or three stall lines of any kind within a minute, runs `/usr/local/bin/wwan-reset -y`, then waits out a five-minute cool-down. There is no gate on other connectivity: a stalled modem is a dead standby uplink. |
| `wwan.test.sh` | Renders both scripts with example values and checks that every placeholder is known, none survives, and both parse as bash. |

## Placeholders

The scripts are templates: four `@NAME@` markers are replaced when they are installed, so the
installed text carries the values of the machine and nothing else.

| Placeholder | In | Value |
|---|---|---|
| `@MACHINE@` | `wwan-reset.sh` | The machine the tool is installed on, for the header comment. |
| `@PCI_ADDR@` | `wwan-reset.sh` | PCI address of the modem, as in `/sys/bus/pci/devices/` (see `lspci -D`). |
| `@GATE_REMOVED@` | `wwan-watchdog.sh` | Date of the change that removed the Wi-Fi gate, for the header comment. |
| `@NIXNET_CONFIG@` | `wwan-watchdog.sh` | Where the machine's uplink ranking is configured, for the header comment. |

Install the two scripts as `/usr/local/bin/wwan-reset` and `/usr/local/bin/wwan-watchdog` and run
the watchdog as a root service. Needs `mmcli` (ModemManager), `journalctl`, `logger`, `modprobe`
and `systemctl`.

## Check

```sh
bash contrib/wwan/wwan.test.sh
```
