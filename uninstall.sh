#!/bin/sh
sudo systemctl disable --now rdk-x5-wifi-watchdog.timer 2>/dev/null || true
sudo rm -f /usr/local/sbin/rdk-x5-wifi-watchdog /etc/systemd/system/rdk-x5-wifi-watchdog.service /etc/systemd/system/rdk-x5-wifi-watchdog.timer
sudo systemctl daemon-reload
echo "Removed (settings kept in /etc/default/rdk-x5-wifi-watchdog)."
