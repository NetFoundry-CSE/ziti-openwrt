#!/usr/bin/env bash
# Repack an aarch64_cortex-a53 .ipk for GL.iNet QSDK devices.
#
# GL.iNet firmware 4.5+ (23.05-based) labels its arch aarch64_cortex-a53_neon-vfpv4.
# Our SDK builds produce aarch64_cortex-a53 IPKs. The binaries are identical;
# only the Architecture: field in the control file needs updating. opkg refuses
# to install on label mismatch, so we repack before copying to the device.
#
# Usage:
#   tools/repack-gl-inet.sh [build/aarch64_cortex-a53/*.ipk ...]
#
# If no arguments are given, repacks every non-_all IPK in build/aarch64_cortex-a53/.
# Repacked files are written to build/gl-inet/ with _neon-vfpv4 in the filename.
# Architecture: all IPKs (luci-app-ziti) are copied as-is; they need no relabeling.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

SRC_ARCH="aarch64_cortex-a53"
DST_ARCH="aarch64_cortex-a53_neon-vfpv4"
OUT_DIR="$REPO_ROOT/build/gl-inet"

# Portable in-place sed: GNU sed uses -i, BSD sed (macOS) needs -i ''
sedi() {
  if sed --version 2>/dev/null | grep -q GNU; then
    sed -i "$@"
  else
    sed -i '' "$@"
  fi
}

# Portable tar flags: GNU tar supports --owner/--group, BSD tar does not
tar_create() {
  local out="$1"; shift
  if tar --version 2>/dev/null | grep -q GNU; then
    tar -czf "$out" "$@" --owner=0 --group=0
  else
    tar -czf "$out" "$@"
  fi
}

mkdir -p "$OUT_DIR"

# Collect input IPKs
if [ "$#" -gt 0 ]; then
  IPKS=("$@")
else
  mapfile -t IPKS < <(ls "$REPO_ROOT/build/$SRC_ARCH/"*.ipk 2>/dev/null || true)
fi

if [ "${#IPKS[@]}" -eq 0 ]; then
  echo "No .ipk files found. Run tools/build-sdk.sh first." >&2
  exit 1
fi

for src in "${IPKS[@]}"; do
  base="$(basename "$src")"

  # Architecture: all packages need no relabeling — copy straight through
  arch_field="$(tar -xzOf "$src" ./control.tar.gz 2>/dev/null | tar -xzO ./control 2>/dev/null | grep '^Architecture:' | awk '{print $2}')"
  if [ "$arch_field" = "all" ]; then
    cp "$src" "$OUT_DIR/$base"
    echo "copied (arch=all): $base"
    continue
  fi

  out_base="${base//_${SRC_ARCH}.ipk/_${DST_ARCH}.ipk}"
  out="$OUT_DIR/$out_base"

  REPACK="$(mktemp -d)"
  trap 'rm -rf "$REPACK"' EXIT

  mkdir -p "$REPACK/extracted" "$REPACK/control"
  tar -xzf "$src"   -C "$REPACK/extracted"
  tar -xzf "$REPACK/extracted/control.tar.gz" -C "$REPACK/control"

  sedi "s/^Architecture: ${SRC_ARCH}\$/Architecture: ${DST_ARCH}/" "$REPACK/control/control"

  tar_create "$REPACK/extracted/control.tar.gz" -C "$REPACK/control" .
  tar_create "$out" -C "$REPACK/extracted" debian-binary control.tar.gz data.tar.gz

  trap - EXIT
  rm -rf "$REPACK"

  # Sanity check
  actual="$(tar -xzOf "$out" ./control.tar.gz | tar -xzO ./control | grep '^Architecture:')"
  echo "repacked: $out_base  ($actual)"
done

echo ""
echo "Output in $OUT_DIR"
echo "Copy to device with:  scp -O $OUT_DIR/*.ipk root@<router-ip>:/tmp/"
echo "Then on device:       opkg update && opkg install /tmp/*.ipk"
