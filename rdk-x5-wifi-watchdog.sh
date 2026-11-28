#!/usr/bin/env bash
# rdk-x5-wifi-watchdog: keeps the RDK X5 on the network when its Wi-Fi hangs.
# Copyright (C) 2026 QuantaByte Private Limited. GPL-2.0-only.
# https://github.com/QuantabytePK/rdk-x5-wifi-watchdog
#
# The AIC8800 Wi-Fi chip on the RDK X5 sometimes stops passing traffic: dmesg
# fills with "tx msg fc retry fail" and the board drops off the network until
# it is rebooted. Run every 30 s by a systemd timer, this script climbs a
# recovery ladder:
#   1. a couple of failed pings to the gateway -> reconnect wlan0 (NetworkManager)
#   2. still failing, and dmesg shows the firmware hang -> reload the aic8800
#      driver (at most once per RELOAD_GAP seconds)
#   3. Ethernet with a cable but no gateway -> reapply its connection
# It leaves wlan0 alone while it runs as a hotspot (access point).
#
# Settings: /etc/default/rdk-x5-wifi-watchdog. DRY_RUN=1 logs what it would do.

IFACE=wlan0
ETH=eth0
GATEWAY=""             # empty: use the interface's default route
RECONNECT_AFTER=2      # misses before reconnecting
RELOAD_AFTER=4         # misses before a driver reload is considered
RELOAD_GAP=1800        # seconds between driver reloads
HANG_SIGNATURE="tx msg fc retry fail"
DRY_RUN=0
[ -r /etc/default/rdk-x5-wifi-watchdog ] && . /etc/default/rdk-x5-wifi-watchdog

STATE=/run/rdk-x5-wifi-watchdog
mkdir -p "$STATE"
log() { logger -t rdk-x5-wifi-watchdog "$*"; [ -t 1 ] && echo "$*"; }
run() { if [ "$DRY_RUN" = 1 ]; then log "dry run: $*"; else "$@" >/dev/null 2>&1; fi; }

gateway() {  # $1 interface
  [ -n "$GATEWAY" ] && { echo "$GATEWAY"; return; }
  ip route show default dev "$1" 2>/dev/null | awk '{print $3; exit}'
}

# Wi-Fi in access-point mode (a hotspot) has no gateway to ping: leave it alone.
if iw dev "$IFACE" info 2>/dev/null | grep -q "type AP"; then
  echo 0 > "$STATE/miss"
else
  gw=$(gateway "$IFACE")
  miss=$(cat "$STATE/miss" 2>/dev/null || echo 0)
  if [ -n "$gw" ] && ping -c 2 -W 2 -I "$IFACE" "$gw" >/dev/null 2>&1; then
    echo 0 > "$STATE/miss"
  else
    miss=$((miss + 1)); echo "$miss" > "$STATE/miss"
    target=${gw:-"no gateway"}
    if (( miss >= RECONNECT_AFTER && miss < RELOAD_AFTER )); then
      log "$IFACE cannot reach $target ($miss misses), reconnecting"
      run nmcli dev disconnect "$IFACE"; sleep 2; run nmcli dev connect "$IFACE"
    elif (( miss >= RELOAD_AFTER )); then
      # Reloading aic8800_bsp power-cycles a rail shared with the USB hub and
      # the Ethernet PHY (they drop for a few seconds), so it is done only for
      # the firmware-hang signature, never for an ordinary "no Wi-Fi here".
      now=$(date +%s); last=$(cat "$STATE/last_reload" 2>/dev/null || echo 0)
      if dmesg | tail -400 | grep -q "$HANG_SIGNATURE" && (( now - last > RELOAD_GAP )); then
        echo "$now" > "$STATE/last_reload"
        log "$IFACE firmware hang ($miss misses), reloading the aic8800 driver"
        run nmcli dev disconnect "$IFACE"
        run modprobe -r aic8800_fdrv aic8800_bsp; sleep 2
        run modprobe aic8800_bsp; run modprobe aic8800_fdrv; sleep 8
        run nmcli dev connect "$IFACE"
        run dmesg -C   # so the old signature does not trigger again
      elif (( miss % 10 == 0 )); then
        log "$IFACE still cannot reach $target ($miss misses), reconnecting"
        run nmcli dev connect "$IFACE"
      fi
    fi
  fi
fi

# Ethernet: only when a cable is plugged in
if [ "$(cat /sys/class/net/$ETH/carrier 2>/dev/null)" = "1" ]; then
  egw=$(gateway "$ETH")
  if [ -n "$egw" ] && ! ping -c 2 -W 2 -I "$ETH" "$egw" >/dev/null 2>&1; then
    log "$ETH has link but cannot reach $egw, reconnecting"
    run nmcli dev reapply "$ETH" || { run nmcli dev disconnect "$ETH"; run nmcli dev connect "$ETH"; }
  fi
fi
exit 0
