#!/usr/bin/env bash
# ============================================================================
# 从上游种子配置派生「只构建一个机型」的 .config
#
#   用法: .github/ci/prepare-config.sh <openwrt 目录> [设备 profile]
#   例:   bash .github/ci/prepare-config.sh ./openwrt qihoo_360t7
#
# 种子配置 defconfig/mt7981-ax3000.config 选中了 mt7981 全家桶（上百个机型），
# 这里把它删成单机型，其余（闭源 mt_wifi / HNAT / warp / l1parser / 主题等）
# 原样保留，所以固件能力始终跟随上游分支，不会因为手工抄配置而过期。
# ============================================================================
set -euo pipefail

TOPDIR=${1:?用法: prepare-config.sh <openwrt 目录> [设备 profile] [variant]}
DEVICE=${2:-qihoo_360t7}
VARIANT=${3:-full}
CI_DIR=$(cd "$(dirname "$0")" && pwd)

case "$VARIANT" in
full) VARIANT_CFG=extra.config ;;
ap) VARIANT_CFG=ap.config ;;
*)
	echo "错误: 未知 variant '${VARIANT}'（可选: full / ap）" >&2
	exit 1
	;;
esac

cd "$TOPDIR"

FILOGIC_MK=target/linux/mediatek/image/filogic.mk
if ! grep -q "define Device/${DEVICE}\$" "$FILOGIC_MK"; then
	echo "错误: $FILOGIC_MK 中没有 Device/${DEVICE}" >&2
	echo "可用机型:" >&2
	grep -o 'define Device/[a-z0-9_-]*' "$FILOGIC_MK" | sed 's|define Device/|  |' >&2
	exit 1
fi

SEED=defconfig/mt7981-ax3000.config
if [ ! -f "$SEED" ]; then
	echo "错误: 找不到种子配置 $SEED（上游分支结构变了？）" >&2
	exit 1
fi

cp "$SEED" .config

# 删掉「所有机型都选」的行，只留目标机型
sed -i -E '/^#? ?CONFIG_TARGET_DEVICE_/d' .config

{
	echo ""
	echo "# ===== 由 .github/ci/prepare-config.sh 生成 ====="
	echo "CONFIG_TARGET_DEVICE_mediatek_filogic_DEVICE_${DEVICE}=y"
	echo "CONFIG_TARGET_DEVICE_PACKAGES_mediatek_filogic_DEVICE_${DEVICE}=\"\""
	echo "CONFIG_CCACHE=y"
	echo "CONFIG_CCACHE_DIR=\"${CCACHE_DIR:-$PWD/.ccache}\""
} >>.config

# 仓库内的变体片段（full -> extra.config，ap -> ap.config）
if [ -f "$CI_DIR/$VARIANT_CFG" ]; then
	cat "$CI_DIR/$VARIANT_CFG" >>.config
fi

# workflow 传入的临时片段（分号分隔多行）
if [ -n "${EXTRA_CONFIG:-}" ]; then
	printf '%s\n' "$EXTRA_CONFIG" | tr ';' '\n' >>.config
fi

# 规范化，并补齐依赖的默认值
make defconfig

# ---- 自检 ----
grep -q "^CONFIG_TARGET_DEVICE_mediatek_filogic_DEVICE_${DEVICE}=y" .config ||
	{ echo "错误: 生成后目标机型未选中" >&2; exit 1; }
grep -q '^CONFIG_PACKAGE_kmod-mt_wifi=y' .config ||
	{ echo "错误: 闭源 mt_wifi 驱动未启用" >&2; exit 1; }
# 闭源驱动 + 无线 UI 是这套固件的核心，缺一不可；被 defconfig 丢掉通常意味着
# 上游 feeds 改名或依赖断裂，此时宁可让 CI 失败，也不要产出没有无线界面的固件
grep -q '^CONFIG_PACKAGE_luci-app-mtwifi-cfg=y' .config ||
	{ echo "错误: luci-app-mtwifi-cfg（MTK 无线设置界面）未启用" >&2; exit 1; }

# ---- 可选: 自定义 rootfs 文件 (.github/ci/files/ 覆盖到 openwrt/files/) ----
if [ -d "$CI_DIR/files" ] && [ -n "$(ls -A "$CI_DIR/files")" ]; then
	mkdir -p files
	cp -a "$CI_DIR/files/." files/
	echo "已合并自定义 files/"
fi

echo "配置就绪: ${DEVICE} / ${VARIANT}  选中机型: $(grep -c '^CONFIG_TARGET_DEVICE_[A-Za-z0-9_]*=y' .config) 个"
