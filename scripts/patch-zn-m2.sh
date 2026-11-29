#!/usr/bin/env bash
set -euo pipefail

# Apply ZN-M2 (IPQ6000, No-WiFi, USB3 enabled) support onto ImmortalWrt openwrt-25.12
# Usage: scripts/patch-zn-m2.sh <openwrt_dir> <repo_root>

OPENWRT_DIR="${1:?missing openwrt_dir}"
REPO_ROOT="${2:?missing repo_root}"

echo ">>> [1/5] Installing ipq6000-m2.dts"
install -m 0644 \
  "$REPO_ROOT/patches/zn_m2/ipq6000-m2.dts" \
  "$OPENWRT_DIR/target/linux/qualcommax/files/arch/arm64/boot/dts/qcom/ipq6000-m2.dts"

echo ">>> [2/5] Registering Device/zn_m2 in target/linux/qualcommax/image/ipq60xx.mk"
MK_FILE="$OPENWRT_DIR/target/linux/qualcommax/image/ipq60xx.mk"
if ! grep -q "define Device/zn_m2" "$MK_FILE"; then
  cat >> "$MK_FILE" <<'EOF'

define Device/zn_m2
	$(call Device/FitImage)
	$(call Device/UbiFit)
	DEVICE_VENDOR := ZN
	DEVICE_MODEL := M2
	BLOCKSIZE := 128k
	PAGESIZE := 2048
	SOC := ipq6000
	DEVICE_DTS_CONFIG := config@cp03-c1
	DEVICE_PACKAGES :=
endef
TARGET_DEVICES += zn_m2
EOF
fi

echo ">>> [3/5] Registering zn,m2 in 02_network and platform.sh"
NET_FILE="$OPENWRT_DIR/target/linux/qualcommax/ipq60xx/base-files/etc/board.d/02_network"
if ! grep -q "zn,m2" "$NET_FILE"; then
  # Patch ONLY the first occurrence (ipq60xx_setup_interfaces), NOT ipq60xx_setup_macs
  # (ZN-M2 has no 'factory' MTD partition; matching setup_macs yields corrupt wan macaddr ':')
  sed -i '0,/qihoo,360v6)/s/qihoo,360v6)/zn,m2|\\\n\tqihoo,360v6)/' "$NET_FILE"
fi

UPG_FILE="$OPENWRT_DIR/target/linux/qualcommax/ipq60xx/base-files/lib/upgrade/platform.sh"
if ! grep -q "zn,m2" "$UPG_FILE"; then
  sed -i '/qihoo,360v6)/i\\tzn,m2|\\' "$UPG_FILE"
fi

echo ">>> [4/6] Stripping Wi-Fi & automount from qualcommax/ipq60xx DEFAULT_PACKAGES"
sed -i 's/kmod-ath11k-ahb//g; s/wpad-openssl//g; s/automount//g' \
  "$OPENWRT_DIR/target/linux/qualcommax/Makefile"
sed -i '/ath11k-firmware-ipq6018/d' \
  "$OPENWRT_DIR/target/linux/qualcommax/ipq60xx/target.mk"

echo ">>> [5/6] Appending OpenWrt-nikki feed to feeds.conf.default"
FEEDS_FILE="$OPENWRT_DIR/feeds.conf.default"
if ! grep -q "OpenWrt-nikki" "$FEEDS_FILE"; then
  echo "src-git nikki https://github.com/nikkinikki-org/OpenWrt-nikki.git;main" >> "$FEEDS_FILE"
fi

echo ">>> [6/6] Verifying injected zn,m2 hooks"
grep -n -C 2 "zn_m2" "$MK_FILE"
grep -n -C 2 "zn,m2" "$NET_FILE"
grep -n -C 2 "zn,m2" "$UPG_FILE"
tail -n 3 "$FEEDS_FILE"
