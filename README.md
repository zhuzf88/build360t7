# ImmortalWrt 25.12 · 360T7（MTK 闭源驱动）GitHub Actions 构建

用 GitHub Actions 从 [chasey-dev/immortalwrt-mt798x-rebase](https://github.com/chasey-dev/immortalwrt-mt798x-rebase)
的 `25.12` 分支构建 **360T7** 固件，带 MediaTek 闭源 wifi 驱动（`mt_wifi`）+
硬件加速（HNAT / WHNAT / warp）。

本仓库只放**构建脚本和配置**，固件源码在运行时从上游 clone，所以上游一更新，
重跑一次就能拿到新固件，不会出现手工抄 `.config` 过期的问题。

## 目录结构

```
.github/
├── workflows/build.yml     # 构建主流程（workflow_dispatch 手动触发）
└── ci/
    ├── prepare-config.sh   # 从上游种子配置派生「只含 360T7」的 .config
    ├── extra.config        # 要加/减的包写这里
    └── files/              # 可选：自定义 rootfs 文件，覆盖到 openwrt/files/
```

## 上手三步

1. 新建一个 GitHub 仓库（**用 fork 固件仓库也可以，但更推荐空仓库**，只放本目录内容）。
2. 把 `.github/` 整个目录（保持层级）提交上去。
3. 打开仓库的 **Actions** → 左侧 `Build ImmortalWrt 360T7` → **Run workflow**。

默认参数就是 360T7 原厂布局 + 闭源驱动，直接点运行即可。首次约 **2–3 小时**
（冷缓存），之后有 `dl` + `ccache` 缓存会快不少。

## Workflow 参数

| 参数 | 默认 | 说明 |
| --- | --- | --- |
| `device` | `qihoo_360t7` | 目标机型，见下表 |
| `variant` | `full` | `full` = 路由（含 passwall）、`ap` = 纯 AP 精简版 |
| `source_ref` | `25.12` | 分支 / tag / commit SHA，可用于固定到某个提交 |
| `extra_config` | 空 | 临时追加的 `.config` 行，用分号 `;` 分隔，例如 `CONFIG_PACKAGE_htop=y` |

支持的机型（同一份 MT7981 闭源驱动配置，切换只是换 `device`）：

| `device` | 机型 | 说明 |
| --- | --- | --- |
| `qihoo_360t7` | 360T7 | 原厂 UBI 布局，产出 `sysupgrade.itb` |
| `qihoo_360t7-ubi` | 360T7 (UBI) | 已刷 OpenWrt U-Boot 才用 |
| `cmcc_rax3000m` | CMCC RAX3000M | NAND / eMMC 共用一套镜像（DTS overlay 自动区分） |
| `cmcc_rax3000me` | CMCC RAX3000Me | RAX3000M 的无 USB 衍生版 |
| `xiaomi_mi-router-ax3000t` | 小米 AX3000T | 另有 `-ubootmod` / `-mtkuboot` 变体 |
| `cmcc_a10` | CMCC A10 | 另有 `-stock` / `-ubootmod` 变体 |

工作流里也留了注释掉的每周定时构建（`schedule`），需要跟随上游就取消注释。

## 产物

artifact 名形如 `immortalwrt-25.12-<机型>-<variant>-<时间>`，内容：

| 文件 | 用途 |
| --- | --- |
| `*qihoo_360t7-squashfs-sysupgrade.itb` | 正常升级用（原厂系统网页 / `sysupgrade` 均可） |
| `*qihoo_360t7-initramfs-recovery.itb` | initramfs 恢复镜像，救砖 / 首次刷机用 |
| `config.final` | 本次构建实际使用的完整 `.config` |
| `SHA256SUMS.txt` | 校验和 |
| `config.buildinfo` / `profiles.json` | 构建元数据 |

**刷机前务必备份原厂分区**（尤其 `art`/factory 区，无线校准数据在里面），刷机有风险。

> `qihoo_360t7` 对应原厂 bootloader 的 UBI 布局，产出 `sysupgrade.itb`；
> 只有当你已经换成 OpenWrt U-Boot 时，才应选 `qihoo_360t7-ubi`。
> 选错会起不来（需要 UART / 编程器救机）。
>
> `cmcc_rax3000m` 一个镜像同时含 NAND / eMMC 两套 DTS（`.dtso` overlay），
> 运行时按设备自动选择，NAND 版直接用它。刷机前在设备上确认
> `cat /tmp/sysinfo/board_name` 是 `cmcc,rax3000m`。

## 固件里有什么

MTK 侧（上游种子配置自带）：

- 闭源 wifi `mt_wifi` 7.6.7.3 + `warp` v2 + `conninfra` + `l1parser`
- HNAT / WHNAT 硬件转发，`kmod-mediatek_hnat`、`kmod-warp`
- `luci-app-mtwifi-cfg`（MTK 无线设置页）、`luci-app-turboacc-mtk`、`luci-app-eqos-mtk`、`luci-app-upnp`
- `luci-theme-bootstrap`（argon 已去掉）、`default-settings-chn` → 界面默认中文（所有 `luci-i18n-*-zh-cn` 自动选中）

两个变体（`variant` 参数）：

| 变体 | 追加内容 | 适用 |
| --- | --- | --- |
| `full` | `luci-app-passwall` + `xray-core` + `v2ray-geoip/geosite`、`curl`（见 `extra.config`） | 主路由（拨号 + 代理 + UPnP/限速） |
| `ap` | 无追加（仅 `CCACHE`），并去掉 passwall / upnp / miniupnpd / eqos-mtk / turboacc-mtk（见 `ap.config`） | 纯 AP / 无线接入点 |

`ap` 变体保留 `mtwifi-cfg` + `firewall` + `package-manager` + 基础模块，**不内置任何开机
脚本**，AP 的网桥/关 DHCP 等设置刷完后在 LuCI 里自己配。

两个变体都不带：`ttyd`、`wol`、`nlbwmon`、`commands`、`argon` 主题。

## 自定义

**加包 / 删包**：改 `.github/ci/extra.config`，把 `CONFIG_PACKAGE_xxx=y` 加进去，
重跑 workflow。注意这里写的包如果当前 feeds 里不存在，`make defconfig` 会静默丢弃
（不会报错），可以用单独的 `extra_config` 参数试包。

**塞自己的配置文件**（如 `/etc/config/network`、免密 ssh key）：放到
`.github/ci/files/`，目录结构与 rootfs 一致，构建时会被合并进 `openwrt/files/`。

**打补丁 / 改源码**：目前没有内置机制；需要的话可在 `build.yml` 的「拉取源码」
之后加一步 `git apply` / `git am`。

## FAQ

**构建失败了怎么办？**
失败的 job 会自动上传 `build-log` artifact（保留 7 天）。workflow 在并行编译
失败后会自动 `make -j1 V=s` 复查，所以日志里通常能直接看到真实报错。
常见原因：某个包依赖断裂、上游 feeds 改名、磁盘不足。

**为什么 `dl` 和 `ccache` 要缓存？**
`dl/` 是源码包（约 1–2 GB），`ccache` 是编译缓存（上限 4 GB，`rules.mk` 里
强制 `CCACHE_NOCOMPRESS`，不设上限会撑爆仓库缓存配额）。二者都用
`run_id` 做 key、前缀做 `restore-keys`，每次构建都会更新。

**以后想装 Passwall，能直接在 LuCI 里装吗？**
可以，但有坑：

1. 25.12 用的是 **apk**（`CONFIG_USE_APK=y`），LuCI「软件包」页可正常用。
2. 镜像里已内置 passwall 需要的全部内核模块（`kmod-nft-socket`、`kmod-nft-tproxy`、
   `kmod-nft-nat`、`kmod-nf-reject[6]`、`kmod-tun`），所以不需要跨树装 kmod
   ——跨树装 kmod 一定失败。
3. 但镜像的软件源由 `feeds.conf` 生成，指向官方
   `https://downloads.immortalwrt.org/releases/25.12-SNAPSHOT`，**不是这份自编固件的产物**。
   官方源里确实有 `luci-app-passwall` / `xray-core` 等，但版本与本地编译不一致，
   可能出现 `unsatisfiable constraints`，或在要求升级 `libc` / `ucode` 时把系统搞坏。
4. 运行时装 `luci-app-passwall` 只装壳和基础依赖，**内核要自己装**（如 `xray-core`），
   然后在 Passwall 页面选对应内核。

更稳的做法：把包写进 `extra.config` 重新构建（本仓库默认已这样带 passwall），
或者用同一棵树编出 `bin/packages/` 自建 apk 源。

**想换机型 / 加别的 mt7981 设备？**
改 `device` 参数即可，前提是 `target/linux/mediatek/image/filogic.mk` 里有对应
`define Device/<名字>`；脚本会先校验，不存在就直接失败并列出可用机型。

**为什么不在上游仓库里开 PR 加 workflow？**
上游没有 CI（`.github` 下只有 ISSUE_TEMPLATE），且它的种子配置会一次构建上百个机型，
不适合 Actions 的 6 小时 / 磁盘限制。本方案在构建前裁剪成单机型。

## 注意

- 构建 job 限制 `timeout-minutes: 350`，避开 GitHub 的 6 小时硬上限。
- Runner 上会先删掉 .NET / Android SDK / GHC 等预装件腾出磁盘（约 50 GB 可用）。
- 构建全程只读上游源码，不向上游推送任何东西；本仓库默认不发布 Release。
