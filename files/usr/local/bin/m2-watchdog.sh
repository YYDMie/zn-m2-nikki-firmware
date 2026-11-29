#!/bin/sh
# ZN-M2 lightweight zero-NAND-wear service watchdog (cron every 2 min)
# Strictly uses BusyBox pidof (no pgrep) and respects UCI enabled flags.

if [ ! -d /tmp/agh-stats ] || [ ! -d /tmp/agh-querylog ]; then
	mkdir -p /tmp/agh-querylog /tmp/agh-stats
	chown adguardhome:adguardhome /tmp/agh-querylog /tmp/agh-stats
	chmod 750 /tmp/agh-querylog /tmp/agh-stats
fi

if [ "$(uci -q get adguardhome.config.enabled)" = "1" ] && ! pidof AdGuardHome >/dev/null 2>&1; then
	/etc/init.d/adguardhome restart >/dev/null 2>&1
fi

if [ "$(uci -q get nikki.config.enabled)" = "1" ] && ! pidof mihomo >/dev/null 2>&1; then
	/etc/init.d/nikki restart >/dev/null 2>&1
fi
