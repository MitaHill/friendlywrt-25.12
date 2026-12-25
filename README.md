# FriendlyWRT 25.12

通过 GitHub Actions 手动触发编译以下 4 个 FriendlyWRT 25.12 固件镜像（`ubuntu-22.04` 原生 `x86_64`，含磁盘清理、浅克隆及 Artifact 上传）：

| 工作流 | SoC Manifest | 内核分支 | Device `.mk` | 镜像目标 | eMMC 刷机助手 |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `build-r2s-tf` | `rk3328.xml` | 6.6 | `nanopi_r2s.mk` | `sd-img` | 不包含 |
| `build-r3s-tf` | `rk3566.xml` | 6.1 | `rk3566.mk` | `sd-img` | 不包含 |
| `build-r3s-emmc` | `rk3566.xml` | 6.1 | `rk3566.mk` | `emmc-img` (eFlasher) | 包含 |
| `build-r4s-tf` | `rk3399.xml` | 6.6 | `nanopi_r4s.mk` | `sd-img` | 不包含 |

## 内置 kmod、插件与预编译成品

- **kmod（排除旧版 `iptables` 系列）**：
  - `kmod-nft-tproxy`、`kmod-nft-socket`、`kmod-nft-nat`
  - `kmod-nf-reject`、`kmod-nf-reject6`
  - `kmod-inet-diag`、`kmod-netlink-diag`
  - `kmod-tun`、`kmod-dummy`
  - `kmod-nft-fullcone`（来自 `fullcone-nat-nftables/nft-fullcone`）
- **PassWall**：`luci-app-passwall`（Nftables 透明代理）、`chinadns-ng`、`smartdns`（仅保留核心组件，移除 `luci-app-smartdns`）、`Sing-Box`、`Xray`、`Hysteria`（Hysteria2）、`Geoview`、`v2ray-geoip`、`v2ray-geosite`、以及从 `teddysun/v2ray-plugin` GitHub Release 预下载的 `v2ray-plugin`（`/usr/bin/v2ray-plugin`）
- **Nikki + Mihomo + Zashboard**：`nikki`、`luci-app-nikki`、从 `MetaCubeX/mihomo` GitHub Release 预下载的 `mihomo`（`/usr/libexec/mihomo` + `/usr/bin/mihomo`），以及预载至 `/etc/nikki/run/ui/` 的 Zashboard
- **Bandix + 地理位置数据库**：`bandix`（GitHub Release 预编译 Rust 二进制）、`luci-app-bandix`，以及预载至 `/usr/share/bandix-geoip/` 的 `GeoLite2-City.mmdb` 与 `GeoLite2-ASN.mmdb`
- **网络、服务与统计**：`luci-app-nlbwmon`、`luci-app-ttyd`、`luci-app-upnp`、`luci-app-sqm`、`luci-app-statistics`（已移除 `adblock`、`aria2`、`ddns`、`hd-idle`、`minidlna`、`samba4`、`watchcat`、`commands`、`diskman`、`luci-app-smartdns` 等冗余插件）

## 使用方法

```bash
# 查看工作流
gh workflow list --repo MitaHill/friendlywrt-25.12

# 手动触发编译（示例：R2S TF）
gh workflow run build-r2s-tf.yml --repo MitaHill/friendlywrt-25.12 --ref main

# 查看运行进度
gh run list --repo MitaHill/friendlywrt-25.12 --limit 5
```

编译完成后，可在 GitHub Actions 对应 run 页面的 Artifacts 区域下载 `.img.gz` 镜像（默认保留 7 天）。
