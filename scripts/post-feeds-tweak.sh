#!/usr/bin/env bash
set -euo pipefail

# Post-feeds tweaks (run AFTER `./scripts/feeds update -a && ./scripts/feeds install -a`)
# Usage: scripts/post-feeds-tweak.sh <openwrt_dir>

OPENWRT_DIR="${1:?missing openwrt_dir}"

TS_MK="$OPENWRT_DIR/feeds/packages/net/tailscale/Makefile"
if [ -f "$TS_MK" ]; then
  echo ">>> Trimming unused Tailscale build tags (strictly keeping ts_include_cli, ssh, osrouter/netstack)"
  EXTRA_OMIT="ts_omit_webclient,ts_omit_drive,ts_omit_capture,ts_omit_debug,ts_omit_outboundproxy,ts_omit_portlist,ts_omit_posture,ts_omit_relayserver,ts_omit_sdnotify,ts_omit_serve,ts_omit_tailnetlock,ts_omit_useproxy,ts_omit_wakeonlan,ts_omit_acme,ts_omit_appconnectors,ts_omit_captiveportal,ts_omit_syspolicy,ts_omit_netlog,ts_omit_doctor"
  if ! grep -q "ts_omit_webclient" "$TS_MK"; then
    sed -i "s|^GO_PKG_TAGS:=.*|&,${EXTRA_OMIT}|" "$TS_MK"
  fi
  grep -n "^GO_PKG_TAGS:=" "$TS_MK"
else
  echo "WARN: $TS_MK not found, skipping Tailscale tag trim"
fi
