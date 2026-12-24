# FriendlyWRT 25.12

完全隔离的 GitHub Actions 风格工作流：**不挂载任何宿主机目录**，不修改 Gitea Runner 配置（`valid_volumes` 保持 `[]`）。每次在 Gitea Actions「工作流」页面手动触发时，Runner 容器会自行签出本仓库、安装编译依赖、拉取对应 SoC 的 FriendlyWRT 25.12 源码、合并 kmod/插件配置并执行编译打包。

| 工作流 | SoC Manifest | 内核分支 | Device `.mk` | 镜像目标 |
| :--- | :--- | :--- | :--- | :--- |
| `build-r2s-tf` | `rk3328.xml` | 6.6 | `nanopi_r2s.mk` | `sd-img` |
| `build-r3s-tf` | `rk3566.xml` | 6.1 | `rk3566.mk` | `sd-img` |
| `build-r3s-emmc` | `rk3566.xml` | 6.1 | `rk3566.mk` | `emmc-img` (eFlasher) |
| `build-r4s-tf` | `rk3399.xml` | 6.6 | `nanopi_r4s.mk` | `sd-img` |

## 内置 kmod 与插件

- **kmod（排除旧版 `iptables` 系列）**：
  - `kmod-nft-tproxy`、`kmod-nft-socket`、`kmod-nft-nat`
  - `kmod-nf-reject`、`kmod-nf-reject6`
  - `kmod-inet-diag`、`kmod-netlink-diag`
  - `kmod-tun`、`kmod-dummy`
  - `kmod-nft-fullcone`（由 `scripts/prepare-feeds.sh` 从 `fullcone-nat-nftables/nft-fullcone` 拉取）
- **插件**：
  - `luci-app-passwall`（最新版，仅启用 `Nftables_Transparent_Proxy`）
  - `bandix` + `luci-app-bandix`（最新版）
  - `luci-app-upnp`（OpenWrt 官方 `luci` feed）

## Gitea Runner 说明

- **实例地址**：`http://nanopi-m6.lan:3002/`（SSH 端口 `2222`）
- **工作流标签**：`ubuntu-latest`（对应当前 `local-runner` 的 `docker://node:20-bookworm`），无需修改 `/opt/gitea/runner/config.yaml`。
- **可选仓库变量**：如后续将 `friendlywrt_manifests` 镜像到本机 Gitea，可在仓库 Settings -> Actions -> Variables 中设置 `FRIENDLYWRT_MANIFEST_URL` 指向你的 Gitea 镜像地址。
- **架构提醒**：当前宿主机为 `NanoPi-M6 (aarch64)`。FriendlyElec 的 `prebuilts` 工具链和部分 `sd-fuse` 工具通常为 `x86_64` 二进制；若容器内编译出现 `Exec format error`，需确认 `qemu-user-static` 或改用 `x86_64` Runner。

## 推送到 Gitea 并触发编译

```bash
cd /root/friendly-wrt/friendlywrt-25.12
git add .
git commit -m "Add isolated FriendlyWRT 25.12 Gitea Runner workflows"
git remote add origin http://nanopi-m6.lan:3002/mitahill/<仓库名>.git
git push -u origin main
```

推送后打开 Gitea 仓库的「工作流」页面，在左侧栏选择对应工作流点击「运行工作流」即可。
