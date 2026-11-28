#!/bin/sh
# Install the watchdog and start its timer.
set -e
cd "$(dirname "$0")"
sudo install -m 755 rdk-x5-wifi-watchdog.sh /usr/local/sbin/rdk-x5-wifi-watchdog
sudo install -m 644 rdk-x5-wifi-watchdog.service rdk-x5-wifi-watchdog.timer /etc/systemd/system/
[ -e /etc/default/rdk-x5-wifi-watchdog ] || sudo install -m 644 default.conf /etc/default/rdk-x5-wifi-watchdog
sudo systemctl daemon-reload
sudo systemctl enable --now rdk-x5-wifi-watchdog.timer
echo "Installed. Watch it with: journalctl -t rdk-x5-wifi-watchdog -f"
