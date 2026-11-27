# ZN-M2 极简全内置云编译仓库（ImmortalWrt 25.12 + Nikki）

专为 **兆能 ZN-M2（IPQ6000 / 硬改 1GB RAM / 96.5MiB SLC NAND / 不死 U-Boot）** 定制的**纯有线单臂旁路由**精简固件仓库：

- **底座**：ImmortalWrt 官方 `openwrt-25.12`（Linux `6.12 LTS`，原生 `apk`）+ 极简 `zn_m2` 平台补丁（零树外 NSS 侵入）。
- **核心三大件**：
  - **`Nikki` (`mihomo-meta` + `luci-app-nikki` 中文)**：现代 Clash Meta 透明代理 + 手机/网页可视化面板，原生支持 VLESS-Reality、Hysteria2 端口跳跃与 `mrs` 规则集。
  - **`AdGuardHome v1.0.0` (`luci-app-adguardhome`)**：全内置 + 支持 `querylog` 关写盘、`stats` 走 `/tmp` 零磨损 SLC NAND。
  - **`Tailscale` (`luci-app-tailscale-community`)**：单二进制软链 + 深度 `ts_omit_*` 裁剪（严格保留 `ssh` 与 `osrouter`/`netstack` 子网路由/Exit Node）。
- **极致精简与扩展兼顾**：
  - 彻底移除 Wi-Fi (`ath11k`/`wpad`)、`iStore`、`frpc`、`btrfs`/`ntfs3`/`exfat`/`diskman`、`ppp`/`pppoe`、`odhcpd`、`qca-nss-ecm/drv`。
  - **全内置 96.5MiB SLC NAND（总固件 ~39–42 MiB，剩余 ~48–50 MiB 空间），彻底摆脱 U 盘 Extroot 依赖**；同时保留 **`kmod-usb3` + `uas` + `ext4` + `block-mount`**，插上 U 盘可随时作独立 `/mnt/data` 备份/扩展盘，拔盘也不影响系统运行。
  - 预置 **BBR + fq_codel**、`packet_steering=2`（四核 RPS/RFS 全开）、`cpufreq schedutil 1608MHz`、`etherwake` 按需 WoL、以及精简 `/etc/sysupgrade.conf` 白名单。

---

## 一、3 分钟触发云编译（零密钥，推荐公开库免费无限构建）

1. 在 GitHub 新建一个仓库（例如 `zn-m2-nikki-firmware`）。
2. 将本目录推送到该仓库 `main` 分支：
   ```bash
   cd /root/项目/vps/zn-m2-nikki-firmware
   git init -b main
   git add .
   git commit -m "init: ZN-M2 ImmortalWrt 25.12 + Nikki minimal firmware"
   git remote add origin https://github.com/YYDMie/zn-m2-nikki-firmware.git
   git push -u origin main
   ```
3. 打开仓库 **Actions** → 选择 **Build ZN-M2 Minimal Firmware (ImmortalWrt 25.12 + Nikki)** → 点击 **Run workflow**：
   - `immortalwrt_ref`：保持默认 `openwrt-25.12`；
   - `include_dae`：默认 `false`（仅编译 `Nikki`；如想同固件内做 A/B 对比也可勾 `true`）。
4. 首次冷编译约 **35–50 分钟**（后续带 `dl` 缓存约 **15–25 分钟**），编译完成后自动在 **Releases** 与 **Artifacts** 下载 `*zn_m2-squashfs-sysupgrade.bin` 及 `BUILD_SUMMARY.md`。

---

## 二、安全刷机（首次从 U 盘 Extroot 迁移至全内置 NAND）

> **铁律**：首次去掉 U 盘 Extroot 时，强烈建议**在家用网线直连 LAN 口执行**，切勿在无兜底时远程盲跑 `sysupgrade -n`。

1. **刷前二次确认备份**：先将当前路由器 `/etc/config`、`tailscaled.state`、`AdGuardHome.yaml` 等核心配置导出备份到电脑或独立存储盘。
2. **拔掉旧 Extroot U 盘**：在刷机后重启瞬间物理拔出旧 Extroot U 盘（`sysupgrade -n` 会通过 `nand_do_upgrade` 彻底重建 `ubi0_2`，清除旧裂脑 `fstab`）。
3. **纯净刷入**：上传 `*zn_m2-squashfs-sysupgrade.bin` 后勾选 **“不保留配置”**（或 SSH 执行 `sysupgrade -n /tmp/...sysupgrade.bin`），重启时拔掉旧 Extroot U 盘。
4. **开机即旁路由（免拔主路由网线、免直连改 IP）**：
   - 出厂已默认预设为旁路由 **`100.0.0.2/24`**、网关 **`100.0.0.1`**、**4 个千兆网口全并入 `br-lan`（盲插任意口即通）**、已关闭 LAN DHCPv4/v6（不与主路由冲突）、已预建独立 `tailscale` 防火墙区域；
   - 等待约 1 分钟开机完成，直接在局域网内访问 **`http://100.0.0.2`** 或 `ssh root@100.0.0.2`；
   - 恢复 `Tailscale`（还原 `/etc/tailscale/tailscaled.state` + 通告 `100.0.0.0/24` + 开启 SSH）；
   - 配置 `AdGuardHome`（关闭 `querylog.file_enabled`、`dir_path` 指向 `/tmp/agh-*`、过滤库留 `/etc/adguardhome` 7 天更新；设置 `private_networks: [100.0.0.0/24]` 并关闭 `whois`）；
   - 配置 `Nikki`（透明代理模式选 TProxy 或 Mix，**务必在绕过列表放行 `100.0.0.0/24`、`100.64.0.0/10` 及 `tailscaled` 进程/端口 `41641`**，再导入你的节点配置）。
5. **救砖兜底**：本机已刷不死 U-Boot `21.12.18`，若遇异常断电按住 Reset 上电访问 `192.168.1.1` 即可网页刷回旧固件。

---

## 三、如何把旧 U 盘（或新 USB 3.0 盘）当作独立扩展盘用？

系统已完全跑在内置 96.5MiB SLC NAND 中，如需扩展备份/日志空间：
1. 插上 U 盘（建议清空旧 extroot 分区 `sda1` 防误导，重新格式化为单分区 `ext4`）；
2. 在 LuCI「系统 → 挂载点」将其挂载到 **`/mnt/data`**（挂载选项加 `noatime`，**切勿选作 `/overlay`**）；
3. 平时放配置冷备或可选归档，随时热拔插都不会影响路由器转发与启动。
