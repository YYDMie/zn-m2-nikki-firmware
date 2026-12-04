# ZN-M2 纯有线主路由定制固件（Main-Router Edition / ImmortalWrt 25.12 + Nikki）

专为 **兆能 ZN-M2（IPQ6000 / 硬改 1GB RAM / 128MiB SLC NAND / 主动散热 / 不死 U-Boot）** 定制的**纯有线主路由精简固件仓库（Main-Router Edition）**：

- **底座**：ImmortalWrt 官方 `openwrt-25.12`（Linux `6.12 LTS`，原生 `apk`）+ 极简 `zn_m2` 平台补丁（无树外 NSS 侵入，解锁 `864–1608 MHz` `cpufreq-dt` 超频阶梯）。
- **完整主路由网络栈**：
  - **IPv4 PPPoE**：出厂和保配迁移均关闭 WAN IPv6 自动连接、LAN IPv6 委派及 RA/DHCPv6，`odhcpd` 保留但不自启；dnsmasq 与 AdGuardHome 均过滤 AAAA。出厂分离 `br-lan`（`lan1`–`lan3`）与 `wan`，预置 `modem` 接口（`192.168.1.2/24`）直访桥接光猫。
  - **加固防火墙与防 DNS 泄露**：`firewall4` 默认 `WAN input=REJECT / forward=DROP`、禁用冗余 IPsec 端口、放行 WAN UDP `41641`（Tailscale 直连）、内置双栈 DNS Guard（`/etc/nftables.d/20-m2-dns-guard.nft`，拦截 DoT/DoQ `:853` 与主流公共 DoH `:443`，TCP 使用 `<1 ms` `tcp reset` 快速回绝，强制将 LAN `:53` 劫持到本地 AdGuardHome）。
  - **`AdGuardHome v1.0.0`（零 NAND 磨损）**：内置 `/etc/init.d/agh-tmpfs`（`START=15`）将 `querylog` 与 `statistics` 挂载至 `/tmp/agh-*`（RAM tmpfs）。出厂 DNS `:53` 仅监听 `127.0.0.1` 和 `100.0.0.1`，提供 `.lan` 与 PTR 解析；保留浏览器 DoH 拦截，并预置 `@@||statsig.anthropic.com^$important` 例外规则。
  - **`Nikki` (`mihomo-meta` + `luci-app-nikki` 中文)**：默认 DNS 使用 Cloudflare 两个 DoH 端点，国内域名按规则使用国内 DoH，无 fallback；保留 `whoami` 的 Cloudflare 策略及 `apple-cn`、`microsoft@cn`、`snssdk.com`、目标端口 `9993` 的直连规则。非 `core_only` 模式下启用 `tcp-concurrent`、`unified-delay` 和 TCP 保活（`keep-alive-interval` 为 `15` 秒）；关闭 IPv6 DNS 与代理，保留 `redir-host`、`ARC` DNS 缓存、Sniffer、中国大陆 IPv4 直连绕过及原有端口和 cgroup 排除规则。Nikki 出厂仍默认关闭（`enabled=0`），导入订阅后可按需启用。
  - **`Tailscale` (`luci-app-tailscale-community`)**：单二进制裁剪构建（保留 SSH 与子网路由/Exit Node），预建独立 `tailscale` 防火墙区域。
  - **轻量守护、HTTPS 管理与性能调优**：内置零写盘 `m2-watchdog.sh`（每 2 分钟巡检，纯 `pidof`）、`irqbalance` 多核中断均衡、`conntrack` 诊断、`luci-ssl-openssl`（HTTP `:80` + HTTPS `:443` 并存，不强制跳转）。`99-zn-m2-perf.conf` 保留 BBR、`fq_codel`、RFS `32768` 和 `rp_filter=2`，套接字默认收发缓冲各 `2 MiB`（`2097152` 字节），UDP 接收最小缓冲 `65536` 字节；按现网配置保留同值的 `udp_wmem_min`，Linux 6.12 不使用此项限制 UDP 发送。保留 4 核 `packet_steering=2` 和 `cpufreq schedutil 864–1608 MHz`。
- **极致精简与扩展兼顾**：
  - 彻底移除 Wi-Fi（`ath11k`/`wpad`）、`iStore`、`frpc`、`btrfs`/`ntfs3`/`exfat`/`diskman`、`automount`。
  - **全内置 SLC NAND（固件 ~45 MiB / 90.58 MiB UBI，剩余 ~45 MiB `rootfs_data`）**，同时保留 `kmod-usb3` + `uas` + `ext4` + `block-mount`，插 U 盘可随时挂载为独立 `/mnt/data` 数据/备份盘。

---

## 一、云编译（GitHub Actions）

1. 打开仓库 **Actions** → 选择 **Build ZN-M2 Main-Router Firmware (ImmortalWrt 25.12 + Nikki)** → 点击 **Run workflow**；
2. 参数 `immortalwrt_ref` 保持默认 `openwrt-25.12`，`include_dae` 默认 `false`；
3. 编译完成后在 **Releases** 下载 `*zn_m2-squashfs-sysupgrade.bin`、`sha256sums`、`*.manifest` 及 `BUILD_SUMMARY.md`。

---

## 二、两种升级/恢复模式（升级保配 & 恢复出厂两不误）

### 1. 保留配置升级（如 `r6 → r7`）

- 刷入 `*zn_m2-squashfs-sysupgrade.bin` 并**勾选保留配置**（`sysupgrade` 不加 `-n`）；
- 内置 `/etc/sysupgrade.conf` 精准保留 UCI 配置、AdGuardHome 规则/配置、Nikki 订阅/规则、Tailscale 状态、SSH 公钥、crontab 与自定义脚本（不固化 ROM 二进制与 Nikki 内置脚本）；
- `99-zn-m2-baseline` 先执行幂等迁移，再检查 `/sysupgrade.tgz` 或 `/tmp/sysupgrade.tar` 是否存在，不读取归档内容。保配升级有任一归档时，即使 LAN 仍用默认地址也跳过出厂分支，不覆盖 PPPoE 账号密码、静态租约、Dropbear 密码登录设置、Nikki 订阅/节点和密钥。
- 已有 Nikki 和 AdGuardHome YAML 的迁移需要固件上的 `yq`（Mike Farah v4）。AdGuardHome DNS 使用通配监听时，迁移为 `127.0.0.1` 加 UCI `network.lan.ipaddr` 中所有有效的 LAN IPv4（含同一配置项列出的别名），不读取 Tailscale 的动态地址；若已配置为指定地址，或无法读到有效 LAN IPv4，则保留原监听列表。现有过滤规则保留。

### 2. 纯净刷入 / 恢复出厂（`firstboot` 或 `sysupgrade -n`）

仅当没有恢复归档、LAN 为原厂 `192.168.1.1`（或 `192.168.1.1/24`）且 WAN 协议为 `dhcp` 时，才应用完整的 **Main-Router 基线**。LAN/WAN 配置缺失、无法读取或不匹配时跳过出厂分支。

1. 电脑网线接入 `lan1`/`lan2`/`lan3` 任意口，自动获取 IPv4 地址 `100.0.0.100–249`，默认网关/DNS 均为 **`100.0.0.1`**；
2. 浏览器访问 **`http://100.0.0.1`** 进入 LuCI，在「网络 → 接口 → `wan`」填入宽带 PPPoE 账号密码并保存应用；
3. 拨号成功后**上网与 DNS 立即可用**（AdGuardHome 已用默认公共 DoH 启动，可通过 `http://100.0.0.1:3000` 设置管理密码与过滤规则，桥接光猫可通过 `http://192.168.1.1` 访问）；
4. 按需登录 Tailscale（`tailscale up`）、在 Nikki 导入订阅并开启服务（开启后可将 AdGuardHome 上游切换为 `127.0.0.1:1053`）。

---

## 三、救砖兜底

本机已刷不死 U-Boot，如遇异常断电可按住 Reset 上电，电脑设静态 `192.168.1.x` 访问 `http://192.168.1.1` 网页恢复固件。
