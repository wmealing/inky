#!/bin/bash
# Wi-Fi watchdog for the NUC's MT7601U USB dongle (driver mt7601u), which
# wedges: firmware timeouts in the kernel log, beacon loss, a scan that
# never finishes, connections that die without either end noticing.
#
# Every CHECK_EVERY seconds, ping the router. After FAIL_AFTER seconds of
# nothing but failures: stop NetworkManager, reload the driver, start
# NetworkManager again. If the module won't unload (a wedged driver can
# refuse), the dongle is de-authorised and re-authorised on USB instead,
# which makes the kernel re-probe it from scratch.
#
# Runs as root from net-watchdog.service; logs go to the journal
# (journalctl -u net-watchdog). Installed by `make install-netwatch'.
# Settings can be overridden in /etc/default/net-watchdog.

GATEWAY=192.168.1.1
MODULE=mt7601u
CHECK_EVERY=20        # seconds between pings
FAIL_AFTER=120        # seconds of failed pings before a reset
SETTLE=90             # after a reset, give Wi-Fi this long to reconnect
MAX_RESETS_PER_HOUR=4 # past this, keep watching but stop resetting
[ -r /etc/default/net-watchdog ] && . /etc/default/net-watchdog

log() { echo "$*"; }

reachable() {
    ping -c 3 -W 2 -q "$GATEWAY" >/dev/null 2>&1
}

# The dongle's USB device directory, e.g. /sys/bus/usb/devices/1-4, found
# through whichever interface is bound to $MODULE (its name changes with
# the port: wlp196s0f3u4, wlp196s0f3u1u1, ...).
usb_device() {
    local ifdir
    for ifdir in /sys/bus/usb/drivers/"$MODULE"/*:*; do
        [ -e "$ifdir" ] || continue
        readlink -f "$ifdir/.."
        return
    done
}

reset_wifi() {
    local dev
    dev=$(usb_device)
    log "router $GATEWAY unreachable for ${FAIL_AFTER}s: resetting Wi-Fi (module $MODULE, USB ${dev:-not found})"
    systemctl stop NetworkManager
    if timeout 30 modprobe -r "$MODULE"; then
        sleep 2
        modprobe "$MODULE" || log "modprobe $MODULE failed"
    else
        log "modprobe -r $MODULE failed or hung; re-authorising the USB device instead"
        if [ -n "$dev" ] && [ -w "$dev/authorized" ]; then
            echo 0 > "$dev/authorized"
            sleep 2
            echo 1 > "$dev/authorized"
        else
            log "no USB device to re-authorise"
        fi
    fi
    systemctl start NetworkManager
}

resets=()   # epoch seconds of recent resets
fail_since=0

log "watching $GATEWAY every ${CHECK_EVERY}s; reset after ${FAIL_AFTER}s of failures"
while true; do
    now=$(date +%s)
    if reachable; then
        if [ "$fail_since" -ne 0 ]; then
            log "router reachable again after $((now - fail_since))s"
        fi
        fail_since=0
    else
        [ "$fail_since" -eq 0 ] && { fail_since=$now; log "router $GATEWAY not answering"; }
        if [ $((now - fail_since)) -ge "$FAIL_AFTER" ]; then
            recent=()
            for t in "${resets[@]}"; do
                [ $((now - t)) -lt 3600 ] && recent+=("$t")
            done
            resets=("${recent[@]}")
            if [ "${#resets[@]}" -ge "$MAX_RESETS_PER_HOUR" ]; then
                log "already reset ${#resets[@]} times this hour; not resetting again yet"
            else
                reset_wifi
                resets+=("$now")
                sleep "$SETTLE"
                if reachable; then
                    log "reset worked: router reachable"
                else
                    log "router still unreachable after reset"
                fi
            fi
            fail_since=0
            continue
        fi
    fi
    sleep "$CHECK_EVERY"
done
