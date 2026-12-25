#!/usr/bin/env bash
set -euo pipefail

# Usage: apply-config.sh <workspace_dir> <device_mk> [include_emmc_tools]
# Example: ./scripts/apply-config.sh /path/to/rk3328 nanopi_r2s.mk false

WORKSPACE="${1:?Usage: $0 <workspace_dir> <device_mk> [include_emmc_tools]}"
DEVICE_MK="${2:?Usage: $0 <workspace_dir> <device_mk> [include_emmc_tools]}"
INCLUDE_EMMC_TOOLS="${3:-true}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
FRAGMENT="${REPO_ROOT}/configs/common-plugins-kmods.config"
FW_DIR="${WORKSPACE}/friendlywrt"

if [[ ! -d "${FW_DIR}" ]]; then
  echo "ERROR: FriendlyWRT directory not found: ${FW_DIR}" >&2
  exit 1
fi

# Resolve target config referenced by device .mk (or sibling base.mk)
MK_FILE="$(find "${WORKSPACE}/device/friendlyelec" -maxdepth 3 -name "${DEVICE_MK}" -print -quit || true)"
if [[ -z "${MK_FILE}" ]]; then
  echo "ERROR: Device mk not found: ${DEVICE_MK} under ${WORKSPACE}/device/friendlyelec" >&2
  exit 1
fi

read_config_var() {
  local file="$1"
  grep -E '^(TARGET_)?FRIENDLYWRT_CONFIG=' "${file}" | head -n1 | cut -d= -f2- | tr -d "\"' " || true
}

CONFIG_NAME="$(read_config_var "${MK_FILE}")"
if [[ -z "${CONFIG_NAME}" ]]; then
  BASE_MK="$(dirname "${MK_FILE}")/base.mk"
  if [[ -f "${BASE_MK}" ]]; then
    CONFIG_NAME="$(read_config_var "${BASE_MK}")"
  fi
fi

if [[ "${INCLUDE_EMMC_TOOLS}" == "false" ]]; then
  echo "[config] Disabling device/common/emmc-tools for ${DEVICE_MK}..."
  for mk in "${MK_FILE}" "$(dirname "${MK_FILE}")/base.mk"; do
    if [[ -f "${mk}" ]] && grep -q "device/common/emmc-tools" "${mk}"; then
      sed -i '/device\/common\/emmc-tools/d' "${mk}"
      echo "  - Removed emmc-tools from $(basename "${mk}")"
    fi
  done
else
  echo "[config] Keeping device/common/emmc-tools for ${DEVICE_MK}."
fi

append_config_dir() {
  local dir="$1"
  : > "${FW_DIR}/.config"
  for cfg_part in "${dir}"/*; do
    if [[ -f "${cfg_part}" ]]; then
      echo "  + $(basename "${cfg_part}")"
      cat "${cfg_part}" >> "${FW_DIR}/.config"
      printf '\n' >> "${FW_DIR}/.config"
    fi
  done
}

if [[ -n "${CONFIG_NAME}" && -d "${WORKSPACE}/configs/${CONFIG_NAME}" ]]; then
  echo "[config] Base config directory: ${WORKSPACE}/configs/${CONFIG_NAME}"
  append_config_dir "${WORKSPACE}/configs/${CONFIG_NAME}"
elif [[ -n "${CONFIG_NAME}" && -f "${WORKSPACE}/configs/${CONFIG_NAME}" ]]; then
  echo "[config] Base config file: ${WORKSPACE}/configs/${CONFIG_NAME}"
  cp -f "${WORKSPACE}/configs/${CONFIG_NAME}" "${FW_DIR}/.config"
  printf '\n' >> "${FW_DIR}/.config"
elif [[ -d "${WORKSPACE}/configs/rockchip" ]]; then
  echo "[config] Base config directory (fallback): ${WORKSPACE}/configs/rockchip"
  append_config_dir "${WORKSPACE}/configs/rockchip"
else
  echo "[config] WARNING: No explicit base config found for ${DEVICE_MK}; using existing .config if present."
  touch "${FW_DIR}/.config"
fi

echo "[config] Merging ${FRAGMENT}..."
while IFS= read -r line || [[ -n "${line}" ]]; do
  if [[ "${line}" =~ ^(CONFIG_[A-Za-z0-9_]+)= ]]; then
    key="${BASH_REMATCH[1]}"
    sed -i "/^${key}=/d;/^# ${key} is not set$/d" "${FW_DIR}/.config"
  elif [[ "${line}" =~ ^#\ (CONFIG_[A-Za-z0-9_]+)\ is\ not\ set$ ]]; then
    key="${BASH_REMATCH[1]}"
    sed -i "/^${key}=/d;/^# ${key} is not set$/d" "${FW_DIR}/.config"
  fi
done < "${FRAGMENT}"

{
  printf '\n# --- merged from friendlywrt-25.12 ---\n'
  cat "${FRAGMENT}"
  printf '\n'
} >> "${FW_DIR}/.config"

cd "${FW_DIR}"
export FORCE_UNSAFE_CONFIGURE=1
echo "[config] Running make defconfig..."
make defconfig

echo "[config] Verifying required kmods and plugins..."
REQUIRED_KEYS=(
  "CONFIG_PACKAGE_kmod-nft-tproxy"
  "CONFIG_PACKAGE_kmod-nft-socket"
  "CONFIG_PACKAGE_kmod-nft-nat"
  "CONFIG_PACKAGE_kmod-nf-reject"
  "CONFIG_PACKAGE_kmod-nf-reject6"
  "CONFIG_PACKAGE_kmod-inet-diag"
  "CONFIG_PACKAGE_kmod-netlink-diag"
  "CONFIG_PACKAGE_kmod-tun"
  "CONFIG_PACKAGE_kmod-dummy"
  "CONFIG_PACKAGE_firewall4"
  "CONFIG_PACKAGE_dnsmasq-full"
  "CONFIG_PACKAGE_luci-app-passwall"
  "CONFIG_PACKAGE_luci-app-passwall_Nftables_Transparent_Proxy"
  "CONFIG_PACKAGE_chinadns-ng"
  "CONFIG_PACKAGE_smartdns"
  "CONFIG_PACKAGE_luci-app-passwall_INCLUDE_SmartDNS"
  "CONFIG_PACKAGE_luci-app-passwall_INCLUDE_V2ray_Plugin"
  "CONFIG_PACKAGE_v2ray-plugin"
  "CONFIG_PACKAGE_luci-app-passwall_INCLUDE_Hysteria"
  "CONFIG_PACKAGE_hysteria"
  "CONFIG_PACKAGE_luci-app-passwall_INCLUDE_V2ray_Geodata"
  "CONFIG_PACKAGE_v2ray-geoip"
  "CONFIG_PACKAGE_v2ray-geosite"
  "CONFIG_PACKAGE_mihomo-meta"
  "CONFIG_PACKAGE_nikki"
  "CONFIG_PACKAGE_luci-app-nikki"
  "CONFIG_PACKAGE_bandix"
  "CONFIG_PACKAGE_luci-app-bandix"
  "CONFIG_PACKAGE_luci-app-nlbwmon"
  "CONFIG_PACKAGE_luci-app-ttyd"
  "CONFIG_PACKAGE_luci-app-statistics"
  "CONFIG_PACKAGE_luci-app-upnp"
)

FAILED=0
for key in "${REQUIRED_KEYS[@]}"; do
  if grep -qE "^${key}=y$" .config; then
    echo "  [OK] ${key}=y"
  else
    status="$(grep -E "^(# )?${key}(=| is not set)" .config || echo "MISSING")"
    echo "  [FAIL] ${key} -> ${status}" >&2
    FAILED=1
  fi
done

FORBIDDEN_KEYS=(
  "CONFIG_PACKAGE_luci-app-passwall_Iptables_Transparent_Proxy"
  "CONFIG_PACKAGE_kmod-ipt-tproxy"
  "CONFIG_PACKAGE_luci-app-smartdns"
  "CONFIG_PACKAGE_luci-app-sqm"
  "CONFIG_PACKAGE_luci-app-adblock"
  "CONFIG_PACKAGE_luci-app-aria2"
  "CONFIG_PACKAGE_luci-app-commands"
  "CONFIG_PACKAGE_luci-app-ddns"
  "CONFIG_PACKAGE_luci-app-hd-idle"
  "CONFIG_PACKAGE_luci-app-minidlna"
  "CONFIG_PACKAGE_luci-app-samba4"
  "CONFIG_PACKAGE_luci-app-watchcat"
  "CONFIG_PACKAGE_luci-app-diskman"
)

for forbidden in "${FORBIDDEN_KEYS[@]}"; do
  if grep -qE "^${forbidden}=y$" .config; then
    echo "  [FAIL] Unwanted option unexpectedly enabled: ${forbidden}=y" >&2
    FAILED=1
  else
    echo "  [OK] ${forbidden} disabled"
  fi
done

if [[ -f "${WORKSPACE}/kernel/.config" ]]; then
  echo "[config] Checking kernel BPF options (informational for Bandix):"
  for kopt in CONFIG_BPF_SYSCALL CONFIG_NET_CLS_BPF CONFIG_NET_SCH_INGRESS; do
    val="$(grep -E "^(# )?${kopt}(=| is not set)" "${WORKSPACE}/kernel/.config" || echo "not found")"
    echo "  [kernel] ${val}"
  done
fi

if [[ "${FAILED}" -ne 0 ]]; then
  echo "ERROR: Config verification failed. Review messages above." >&2
  exit 1
fi

echo "[config] All required kmods and plugins verified."
