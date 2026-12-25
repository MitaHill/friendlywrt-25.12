#!/usr/bin/env bash
set -euo pipefail

# Usage: build-target.sh <workspace_dir> <device_mk> <image_target> [clean_build]
# image_target: sd-img | emmc-img
# Example: ./scripts/build-target.sh /path/to/rk3566 rk3566.mk emmc-img false

WORKSPACE="${1:?Usage: $0 <workspace_dir> <device_mk> <image_target> [clean_build]}"
DEVICE_MK="${2:?Usage: $0 <workspace_dir> <device_mk> <image_target> [clean_build]}"
IMAGE_TARGET="${3:?Usage: $0 <workspace_dir> <device_mk> <image_target> [clean_build]}"
CLEAN_BUILD="${4:-false}"

if [[ "${IMAGE_TARGET}" != "sd-img" && "${IMAGE_TARGET}" != "emmc-img" ]]; then
  echo "ERROR: Unsupported image_target '${IMAGE_TARGET}'. Use 'sd-img' or 'emmc-img'." >&2
  exit 1
fi

if [[ ! -x "${WORKSPACE}/build.sh" ]]; then
  echo "ERROR: executable build.sh not found in ${WORKSPACE}" >&2
  exit 1
fi

cd "${WORKSPACE}"

# Required when running OpenWrt / autotools builds as root inside a container
export FORCE_UNSAFE_CONFIGURE=1

if [[ "${CLEAN_BUILD}" == "true" ]]; then
  echo "[build] Cleaning previous FriendlyWRT build outputs..."
  ./build.sh cleanall
fi

echo "[build] Building firmware for ${DEVICE_MK}..."
./build.sh "${DEVICE_MK}"

echo "[build] Checking FriendlyElec nft_fullcone.ko output..."
find "${WORKSPACE}/scripts/sd-fuse/out" -name 'nft_fullcone.ko' -ls || true

echo "[build] Packing image target: ${IMAGE_TARGET}..."
./build.sh "${IMAGE_TARGET}"

if [[ ! -d "${WORKSPACE}/out" ]]; then
  echo "ERROR: Output directory not found: ${WORKSPACE}/out" >&2
  exit 1
fi

echo "[build] Output artifacts in ${WORKSPACE}/out:"
ls -lh "${WORKSPACE}/out/"
