# RDK X5 Wi-Fi watchdog: automatic recovery from AIC8800 Wi-Fi hangs

![RDK X5 Wi-Fi watchdog, made by QuantaByte](docs/og.png)

**RDK X5 Wi-Fi keeps disconnecting?** This watchdog keeps the D-Robotics RDK X5 on the network. It detects when the on-board AIC8800 Wi-Fi stops passing traffic ("tx msg fc retry fail" in dmesg) and recovers it without a reboot.

The RDK X5's Wi-Fi sometimes hangs: the link still looks up, but nothing gets through, and `dmesg` fills with `tx msg fc retry fail`. Until now the only fix was a reboot. On a robot or a headless board, that means walking over to it.

This watchdog checks the network every 30 seconds and climbs a recovery ladder:

| Step | When | What it does |
|---|---|---|
| 1 | 2 failed checks | Reconnects wlan0 through NetworkManager |
| 2 | 4 failed checks **and** the firmware-hang message in dmesg | Reloads the `aic8800` driver (at most once per 30 minutes) |
| 3 | Still failing | Retries the reconnect every 10 checks |
| Ethernet | Cable plugged in but no gateway | Reapplies the eth0 connection |

It leaves Wi-Fi alone while it runs as a **hotspot** (access point mode), since there is no gateway to check.

Why the driver reload is guarded: reloading `aic8800_bsp` power-cycles a rail the X5 shares with its USB hub and Ethernet PHY, so both drop for a few seconds. The watchdog only does it for the real firmware hang, never for an ordinary "no Wi-Fi here".

## Install

On the board:

```bash
git clone https://github.com/QuantabytePK/rdk-x5-wifi-watchdog.git
cd rdk-x5-wifi-watchdog
./install.sh
```

Watch what it does:

```bash
journalctl -t rdk-x5-wifi-watchdog -f
```

Remove it with `./uninstall.sh`.

## Settings

All optional, in `/etc/default/rdk-x5-wifi-watchdog`:

| Setting | Default | Meaning |
|---|---|---|
| `IFACE` | `wlan0` | Wi-Fi interface |
| `ETH` | `eth0` | Ethernet interface |
| `GATEWAY` | the default route | Address to ping |
| `RECONNECT_AFTER` | `2` | Failed checks before reconnecting |
| `RELOAD_AFTER` | `4` | Failed checks before a driver reload is considered |
| `RELOAD_GAP` | `1800` | Seconds between driver reloads |
| `DRY_RUN` | `0` | `1` logs what it would do and changes nothing |

Try it safely first with `DRY_RUN=1`.

## Tested on

RDK X5 (8 GB), RDK OS 3.5.0 (Ubuntu 22.04, kernel 6.1.83), on-board AIC8800 Wi-Fi (`aic8800_fdrv`, SDIO), NetworkManager. It runs on boards in daily use.

## Related

- [rdk-x5-imx708](https://github.com/QuantabytePK/rdk-x5-imx708): Raspberry Pi Camera Module 3 on the RDK X5.
- [rdk-x5-ds3231](https://github.com/QuantabytePK/rdk-x5-ds3231): the right time on the RDK X5 without internet.

## Author and contact

| | |
|---|---|
| Company | QuantaByte Private Limited ([quantabyte.org](https://quantabyte.org), [github.com/QuantabytePK](https://github.com/QuantabytePK)) |
| Author | Malik Zohaib Mustafa ([@zohaibcodes9642](https://github.com/zohaibcodes9642), [LinkedIn](https://www.linkedin.com/in/malikzohaibmustafa)) |
| Email | ceo@quantabyte.org |

For bugs and questions, please open an issue so that others can find the answer.

## Licence

Copyright (C) 2026 QuantaByte Private Limited. Released under GPL-2.0-only: see [LICENSE](LICENSE). Keep the copyright notice and author credit in every copy, and publish your changes if you distribute a changed version. Credit it as: "RDK X5 Wi-Fi watchdog by QuantaByte Private Limited, https://github.com/QuantabytePK/rdk-x5-wifi-watchdog".

This is an independent project, not affiliated with or endorsed by D-Robotics or AICSemi. No warranty: see the licence.
