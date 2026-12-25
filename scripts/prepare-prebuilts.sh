#!/usr/bin/env bash
set -euo pipefail

# Usage: prepare-prebuilts.sh <friendlywrt_workspace_dir>
# Downloads prebuilt GitHub release artifacts to avoid slow/broken source builds
# and preload out-of-the-box UI/databases:
#   1. v2ray-plugin (teddysun/v2ray-plugin, linux-arm64) -> replaces feed Makefile
#   2. mihomo-meta  (MetaCubeX/mihomo, linux-arm64)       -> replaces feed Makefile
#   3. Zashboard UI (Zephyruso/zashboard, dist.zip)       -> /etc/nikki/run/ui/
#   4. Bandix GeoIP (P3TERX/GeoLite.mmdb)                 -> /usr/share/bandix-geoip/

WORKSPACE="${1:?Usage: $0 <workspace_dir>}"
FW_DIR="${WORKSPACE}/friendlywrt"

if [[ ! -d "${FW_DIR}" ]]; then
  echo "ERROR: FriendlyWRT directory not found: ${FW_DIR}" >&2
  exit 1
fi

AUTH_ARGS=()
if [[ -n "${GITHUB_TOKEN:-}" ]]; then
  AUTH_ARGS=(-H "Authorization: Bearer ${GITHUB_TOKEN}")
fi

get_latest_tag() {
  local repo="$1"
  curl -fsSL --retry 3 --max-time 30 "${AUTH_ARGS[@]}" \
    "https://api.github.com/repos/${repo}/releases/latest" \
    | python3 -c "import sys,json; print(json.load(sys.stdin)['tag_name'])"
}

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "${TMP_DIR}"' EXIT

# ------------------------------------------------------------------
# 1. Prebuilt v2ray-plugin (replaces Go source compile in passwall_packages)
# ------------------------------------------------------------------
V2RAY_PLUGIN_DIR="${FW_DIR}/feeds/passwall_packages/v2ray-plugin"
if [[ -d "${V2RAY_PLUGIN_DIR}" ]]; then
  V2RAY_TAG="$(get_latest_tag "teddysun/v2ray-plugin")"
  V2RAY_VER="${V2RAY_TAG#v}"
  V2RAY_URL="https://github.com/teddysun/v2ray-plugin/releases/download/${V2RAY_TAG}/v2ray-plugin-linux-arm64-${V2RAY_TAG}.tar.gz"
  echo "[prebuilt] Downloading v2ray-plugin ${V2RAY_TAG}..."
  curl -fsSL --retry 3 -o "${TMP_DIR}/v2ray-plugin.tar.gz" "${V2RAY_URL}"
  V2RAY_SHA="$(sha256sum "${TMP_DIR}/v2ray-plugin.tar.gz" | awk '{print $1}')"
  mkdir -p "${FW_DIR}/dl"
  cp -f "${TMP_DIR}/v2ray-plugin.tar.gz" "${FW_DIR}/dl/v2ray-plugin-linux-arm64-${V2RAY_TAG}.tar.gz"

  cat > "${V2RAY_PLUGIN_DIR}/Makefile" <<EOF
include \$(TOPDIR)/rules.mk

PKG_NAME:=v2ray-plugin
PKG_VERSION:=${V2RAY_VER}
PKG_RELEASE:=1

PKG_SOURCE:=v2ray-plugin-linux-arm64-${V2RAY_TAG}.tar.gz
PKG_SOURCE_URL:=https://github.com/teddysun/v2ray-plugin/releases/download/${V2RAY_TAG}/
PKG_HASH:=${V2RAY_SHA}

PKG_LICENSE:=MIT
PKG_MAINTAINER:=teddysun

include \$(INCLUDE_DIR)/package.mk

define Package/v2ray-plugin
  SECTION:=net
  CATEGORY:=Network
  SUBMENU:=Web Servers/Proxies
  TITLE:=SIP003 plugin for shadowsocks, based on v2ray (prebuilt arm64)
  URL:=https://github.com/teddysun/v2ray-plugin
  DEPENDS:=@aarch64 +ca-bundle
endef

define Build/Prepare
	mkdir -p \$(PKG_BUILD_DIR)
	tar -xzf "\$(DL_DIR)/\$(PKG_SOURCE)" -C \$(PKG_BUILD_DIR)
endef

define Build/Compile
endef

define Package/v2ray-plugin/install
	\$(INSTALL_DIR) \$(1)/usr/bin
	\$(INSTALL_BIN) \$(PKG_BUILD_DIR)/v2ray-plugin_linux_arm64 \$(1)/usr/bin/v2ray-plugin
endef

\$(eval \$(call BuildPackage,v2ray-plugin))
EOF
  echo "[prebuilt] Replaced v2ray-plugin Makefile with prebuilt ${V2RAY_TAG} (sha256: ${V2RAY_SHA})"
else
  echo "WARNING: ${V2RAY_PLUGIN_DIR} not found; skipping v2ray-plugin prebuilt override."
fi

# ------------------------------------------------------------------
# 2. Prebuilt mihomo-meta (replaces Go source compile in nikki feed)
# ------------------------------------------------------------------
MIHOMO_DIR="${FW_DIR}/feeds/nikki/mihomo-meta"
if [[ -d "${MIHOMO_DIR}" ]]; then
  MIHOMO_TAG="$(get_latest_tag "MetaCubeX/mihomo")"
  MIHOMO_VER="${MIHOMO_TAG#v}"
  MIHOMO_FILE="mihomo-linux-arm64-${MIHOMO_TAG}.gz"
  MIHOMO_URL="https://github.com/MetaCubeX/mihomo/releases/download/${MIHOMO_TAG}/${MIHOMO_FILE}"
  echo "[prebuilt] Downloading mihomo ${MIHOMO_TAG}..."
  curl -fsSL --retry 3 -o "${TMP_DIR}/${MIHOMO_FILE}" "${MIHOMO_URL}"
  MIHOMO_SHA="$(sha256sum "${TMP_DIR}/${MIHOMO_FILE}" | awk '{print $1}')"
  mkdir -p "${FW_DIR}/dl"
  cp -f "${TMP_DIR}/${MIHOMO_FILE}" "${FW_DIR}/dl/${MIHOMO_FILE}"

  cat > "${MIHOMO_DIR}/Makefile" <<EOF
include \$(TOPDIR)/rules.mk

PKG_NAME:=mihomo-meta
PKG_VERSION:=${MIHOMO_VER}
PKG_RELEASE:=1

PKG_SOURCE:=${MIHOMO_FILE}
PKG_SOURCE_URL:=https://github.com/MetaCubeX/mihomo/releases/download/${MIHOMO_TAG}/
PKG_HASH:=${MIHOMO_SHA}

PKG_LICENSE:=GPL-3.0-or-later
PKG_MAINTAINER:=MetaCubeX

include \$(INCLUDE_DIR)/package.mk

define Package/mihomo-meta
  SECTION:=net
  CATEGORY:=Network
  TITLE:=A rule based proxy in Go (prebuilt arm64)
  URL:=https://wiki.metacubex.one
  DEPENDS:=@aarch64 +ca-bundle +ip-full +kmod-inet-diag +kmod-tun
  PROVIDES:=mihomo
  CONFLICTS:=mihomo-alpha
  VARIANT:=meta
  DEFAULT_VARIANT:=1
  ALTERNATIVES:=\\
    300:/usr/bin/mihomo:/usr/libexec/mihomo
endef

define Build/Prepare
	mkdir -p \$(PKG_BUILD_DIR)
	gzip -dc "\$(DL_DIR)/\$(PKG_SOURCE)" > \$(PKG_BUILD_DIR)/mihomo
	chmod 755 \$(PKG_BUILD_DIR)/mihomo
endef

define Build/Compile
endef

define Package/mihomo-meta/install
	\$(INSTALL_DIR) \$(1)/usr/libexec
	\$(INSTALL_BIN) \$(PKG_BUILD_DIR)/mihomo \$(1)/usr/libexec/mihomo
endef

\$(eval \$(call BuildPackage,mihomo-meta))
EOF
  echo "[prebuilt] Replaced mihomo-meta Makefile with prebuilt ${MIHOMO_TAG} (sha256: ${MIHOMO_SHA})"
else
  echo "WARNING: ${MIHOMO_DIR} not found; skipping mihomo-meta prebuilt override."
fi

# ------------------------------------------------------------------
# 3. Preload Zashboard UI for Nikki (/etc/nikki/run/ui/)
# ------------------------------------------------------------------
ZASH_DEST="${FW_DIR}/files/etc/nikki/run/ui"
echo "[prebuilt] Downloading Zashboard UI -> ${ZASH_DEST}..."
curl -fsSL --retry 3 -o "${TMP_DIR}/zashboard.zip" \
  "https://github.com/Zephyruso/zashboard/releases/latest/download/dist.zip"
rm -rf "${ZASH_DEST}" "${TMP_DIR}/zash_extract"
mkdir -p "${ZASH_DEST}" "${TMP_DIR}/zash_extract"
unzip -q "${TMP_DIR}/zashboard.zip" -d "${TMP_DIR}/zash_extract"
if [[ -d "${TMP_DIR}/zash_extract/dist" ]]; then
  cp -a "${TMP_DIR}/zash_extract/dist/." "${ZASH_DEST}/"
else
  cp -a "${TMP_DIR}/zash_extract/." "${ZASH_DEST}/"
fi
echo "[prebuilt] Zashboard UI files installed:"
ls -lh "${ZASH_DEST}/" | head -n 10

# ------------------------------------------------------------------
# 4. Preload Bandix GeoIP database (/usr/share/bandix-geoip/)
# ------------------------------------------------------------------
GEOIP_DEST="${FW_DIR}/files/usr/share/bandix-geoip"
mkdir -p "${GEOIP_DEST}"
echo "[prebuilt] Downloading Bandix GeoIP databases -> ${GEOIP_DEST}..."
for db in GeoLite2-City.mmdb GeoLite2-ASN.mmdb; do
  curl -fsSL --retry 3 -o "${GEOIP_DEST}/${db}" \
    "https://github.com/P3TERX/GeoLite.mmdb/releases/latest/download/${db}"
done
ls -lh "${GEOIP_DEST}/"

echo "[prebuilt] All prebuilt artifacts and databases ready."
