#!/usr/bin/env bash
set -euo pipefail

# Usage: prepare-feeds.sh <friendlywrt_workspace_dir> [skip_feeds_update]
# Example: ./scripts/prepare-feeds.sh /path/to/rk3328 false

WORKSPACE="${1:?Usage: $0 <workspace_dir> [skip_feeds_update]}"
SKIP_UPDATE="${2:-false}"

FW_DIR="${WORKSPACE}/friendlywrt"
FEEDS_CONF="${FW_DIR}/feeds.conf.default"

if [[ ! -d "${FW_DIR}" ]]; then
  echo "ERROR: FriendlyWRT directory not found: ${FW_DIR}" >&2
  exit 1
fi

if [[ ! -f "${FEEDS_CONF}" ]]; then
  echo "ERROR: feeds.conf.default not found: ${FEEDS_CONF}" >&2
  exit 1
fi

# Ensure trailing newline before appending
if [[ -s "${FEEDS_CONF}" ]] && [[ "$(tail -c1 "${FEEDS_CONF}" | wc -l)" -eq 0 ]]; then
  printf '\n' >> "${FEEDS_CONF}"
fi

ensure_feed() {
  local name="$1"
  local url="$2"
  if grep -qE "^src-git[[:space:]]+${name}[[:space:]]+" "${FEEDS_CONF}"; then
    echo "[feeds] '${name}' already present in feeds.conf.default"
  else
    printf 'src-git %s %s\n' "${name}" "${url}" >> "${FEEDS_CONF}"
    echo "[feeds] Added '${name}' -> ${url}"
  fi
}

# 1. PassWall feeds (latest)
ensure_feed "passwall_packages" "https://github.com/Openwrt-Passwall/openwrt-passwall-packages.git;main"
ensure_feed "passwall_luci" "https://github.com/Openwrt-Passwall/openwrt-passwall.git;main"

# 2. Nikki feed (latest)
ensure_feed "nikki" "https://github.com/nikkinikki-org/OpenWrt-nikki.git;main"

# 3. Bandix feeds (latest)
ensure_feed "bandix" "https://github.com/timsaya/openwrt-bandix.git;main"
ensure_feed "bandix_luci" "https://github.com/timsaya/luci-app-bandix.git;main"

# 4. nft-fullcone kernel module (device/common/nft-fullcone only ships etc/ configs)
FULLCONE_DIR="${FW_DIR}/package/kernel/nft-fullcone"
if [[ -d "${FULLCONE_DIR}/.git" ]]; then
  if [[ "${SKIP_UPDATE}" != "true" ]]; then
    echo "[pkg] Updating nft-fullcone..."
    git -C "${FULLCONE_DIR}" pull --ff-only
  else
    echo "[pkg] Skipping nft-fullcone update"
  fi
else
  echo "[pkg] Cloning nft-fullcone into ${FULLCONE_DIR}..."
  rm -rf "${FULLCONE_DIR}"
  git clone --depth 1 https://github.com/fullcone-nat-nftables/nft-fullcone.git "${FULLCONE_DIR}"
fi

cd "${FW_DIR}"

if [[ "${SKIP_UPDATE}" != "true" ]]; then
  echo "[feeds] Updating feeds..."
  ./scripts/feeds update -a
else
  echo "[feeds] Skipping './scripts/feeds update -a'"
fi

echo "[feeds] Installing required feeds..."
./scripts/feeds install -a -p luci
./scripts/feeds install -a -p passwall_packages
./scripts/feeds install -a -p passwall_luci
./scripts/feeds install -a -p nikki
./scripts/feeds install -a -p bandix
./scripts/feeds install -a -p bandix_luci
./scripts/feeds install -a

echo "[feeds] Done."
