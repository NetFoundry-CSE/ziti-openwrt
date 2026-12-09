#!/usr/bin/env bash
# Bash twin of build-sdk.ps1. Same logic, same image, same mounts.
# Usage: tools/build-sdk.sh [-t target] [-p package] [-v openwrt_version] [-u sdk_url]

set -euo pipefail

TARGET="aarch64_cortex-a53"
PACKAGE="ziti-edge-tunnel"
OPENWRT_VERSION="24.10.5"
#SDK_URL="https://downloads.openwrt.org/releases/24.10.5/targets/mediatek/filogic/openwrt-sdk-24.10.5-mediatek-filogic_gcc-13.3.0_musl.Linux-x86_64.tar.zst"
#SDK_URL="https://downloads.openwrt.org/releases/24.10.2/targets/imx/cortexa53/openwrt-sdk-24.10.2-imx-cortexa53_gcc-13.3.0_musl.Linux-x86_64.tar.zst"
SDK_URL=""

while getopts "t:p:v:u:" opt; do
  case "$opt" in
    t) TARGET="$OPTARG" ;;
    p) PACKAGE="$OPTARG" ;;
    v) OPENWRT_VERSION="$OPTARG" ;;
    u) SDK_URL="$OPTARG" ;;
    *) echo "usage: $0 [-t target] [-p package] [-v openwrt_version] [-u sdk_url]" >&2; exit 2 ;;
  esac
done

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
FEED_PATH="$REPO_ROOT/package"
OUT_DIR="$REPO_ROOT/build/$TARGET"
mkdir -p "$OUT_DIR"

# The SDK container runs as uid 1000 (builder); on Linux Docker the host
# uid is preserved, so a dir owned by host uid 1001 (typical CI runner) is
# unwritable to container uid 1000. Open it for the container to write
# .ipks back into. Local Docker Desktop on Windows hides this with uid
# translation; Linux runners do not.
chmod 0777 "$OUT_DIR"

# Default SDK URL mapping (mirrors build-sdk.ps1's table; trim as needed).
if [ -z "$SDK_URL" ]; then
  case "$TARGET" in
    aarch64_cortex-a53)
      case "$OPENWRT_VERSION" in
        21.*)
          SDK_URL="https://downloads.openwrt.org/releases/$OPENWRT_VERSION/targets/mvebu/cortexa53/openwrt-sdk-${OPENWRT_VERSION}-mvebu-cortexa53_gcc-8.4.0_musl.Linux-x86_64.tar.xz"
          ;;
        *)
          SDK_URL="https://downloads.openwrt.org/releases/$OPENWRT_VERSION/targets/mvebu/cortexa53/openwrt-sdk-${OPENWRT_VERSION}-mvebu-cortexa53_gcc-13.3.0_musl.Linux-x86_64.tar.zst"
          ;;
      esac
      ;;
    aarch64_cortex-a53_ipq53xx)
      SDK_URL="https://downloads.openwrt.org/snapshots/targets/qualcommax/ipq53xx/openwrt-sdk-qualcommax-ipq53xx_gcc-13.3.0_musl.Linux-x86_64.tar.zst"
      ;;
    x86_64)
      case "$OPENWRT_VERSION" in
        21.*)
          SDK_URL="https://downloads.openwrt.org/releases/$OPENWRT_VERSION/targets/x86/64/openwrt-sdk-${OPENWRT_VERSION}-x86-64_gcc-8.4.0_musl.Linux-x86_64.tar.xz"
          ;;
        *)
          SDK_URL="https://downloads.openwrt.org/releases/$OPENWRT_VERSION/targets/x86/64/openwrt-sdk-${OPENWRT_VERSION}-x86-64_gcc-13.3.0_musl.Linux-x86_64.tar.zst"
          ;;
      esac
      ;;
    arm_cortex-a15_neon-vfpv4)
      # Netgear R7800, other IPQ806x boards (Qualcomm Krait 400).
      SDK_URL="https://downloads.openwrt.org/releases/$OPENWRT_VERSION/targets/ipq806x/generic/openwrt-sdk-${OPENWRT_VERSION}-ipq806x-generic_gcc-13.3.0_musl_eabi.Linux-x86_64.tar.zst"
      ;;
    arm_cortex-a7_neon-vfpv4)
      # GL.iNet IPQ4018/4019 boards: GL-B1300, GL-AP1300, GL-S1300.
      case "$OPENWRT_VERSION" in
        23.*) SDK_URL="https://downloads.openwrt.org/releases/$OPENWRT_VERSION/targets/ipq40xx/generic/openwrt-sdk-${OPENWRT_VERSION}-ipq40xx-generic_gcc-12.3.0_musl_eabi.Linux-x86_64.tar.xz" ;;
        *)    SDK_URL="https://downloads.openwrt.org/releases/$OPENWRT_VERSION/targets/ipq40xx/generic/openwrt-sdk-${OPENWRT_VERSION}-ipq40xx-generic_gcc-13.3.0_musl_eabi.Linux-x86_64.tar.zst" ;;
      esac
      ;;
    mipsel_24kc)
      # GL.iNet MT7621 boards: GL-MT1300, GL-AR750S, GL-X750, GL-AR300M (newer rev).
      case "$OPENWRT_VERSION" in
        23.*) SDK_URL="https://downloads.openwrt.org/releases/$OPENWRT_VERSION/targets/ramips/mt7621/openwrt-sdk-${OPENWRT_VERSION}-ramips-mt7621_gcc-12.3.0_musl.Linux-x86_64.tar.xz" ;;
        *)    SDK_URL="https://downloads.openwrt.org/releases/$OPENWRT_VERSION/targets/ramips/mt7621/openwrt-sdk-${OPENWRT_VERSION}-ramips-mt7621_gcc-13.3.0_musl.Linux-x86_64.tar.zst" ;;
      esac
      ;;
    *)
      echo "no default SDK URL for target=$TARGET; pass -u" >&2
      exit 2
      ;;
  esac
fi

IMAGE_TAG="openwrt-openziti-sdk:${TARGET}-${OPENWRT_VERSION}"

# 21.02 SDK source packages (binutils-2.35.1 etc.) fail on Debian bookworm's
# GCC 12+. Use Debian bullseye (GCC 10) for 21.02 builds.
case "$OPENWRT_VERSION" in
  21.*) BASE_IMAGE="debian:bullseye-slim" ;;
  *)    BASE_IMAGE="debian:bookworm-slim" ;;
esac

echo "==> Target:          $TARGET"
echo "==> Package:         $PACKAGE"
echo "==> OpenWRT version: $OPENWRT_VERSION"
echo "==> SDK URL:         $SDK_URL"
echo "==> Image tag:       $IMAGE_TAG"
echo "==> Base image:      $BASE_IMAGE"
echo "==> Feed path:       $FEED_PATH"

echo "==> Building (or reusing) image $IMAGE_TAG"
docker build \
  --build-arg "BASE_IMAGE=$BASE_IMAGE" \
  --build-arg "OPENWRT_VERSION=$OPENWRT_VERSION" \
  --build-arg "OPENWRT_TARGET=$TARGET" \
  --build-arg "OPENWRT_SDK_URL=$SDK_URL" \
  -t "$IMAGE_TAG" \
  -f "$SCRIPT_DIR/Dockerfile" \
  "$SCRIPT_DIR"

# Inner build script mounted into the container.
TMP_INNER="$(mktemp)"
trap 'rm -f "$TMP_INNER"' EXIT

cat > "$TMP_INNER" <<EOF
set -euo pipefail
# The SDK's compiler wrapper scripts set LD_PRELOAD to runas.so / libfakeroot.so
# on every invocation. These helpers exist in the full build system but not in
# the stripped SDK tarball, so ld.so prints one warning per compiler call.
# Redirect all stderr through grep to drop these purely cosmetic messages.
exec 2> >(grep -v "cannot be preloaded" >&2)
cd /home/builder/sdk

# When CI restores feeds/ from actions/cache, files come back owned by the
# runner uid (1001), but this container runs as builder (1000). Modern
# git refuses to operate on "foreign-owned" repos with "dubious ownership".
# Whitelist all paths since this container's lifetime is single-job.
git config --global --add safe.directory '*'

{
  echo "src-link local /feed"
  cat feeds.conf.default
} > feeds.conf

# Retry feeds update -- git.openwrt.org TLS is flaky. Clear feeds CONTENTS
# rather than the directory itself; in CI the dir may be a bind-mount from
# the host-side actions cache and rm-ing the mount point fails.
attempt=0
until ./scripts/feeds update -a; do
  attempt=\$((attempt + 1))
  if [ "\$attempt" -ge 4 ]; then
    echo "feeds update failed after \$attempt attempts" >&2
    exit 1
  fi
  echo "feeds update attempt \$attempt failed; retrying after \$((attempt * 5))s" >&2
  ( cd feeds && rm -rf -- * .[!.]* ..?* 2>/dev/null || true )
  sleep \$((attempt * 5))
done

./scripts/feeds install -a

make defconfig

# Some targets (e.g. ipq806x/ARM32) have many kmod-* packages selected by
# defconfig. The kernel .config must exist before any package compilation or
# the first kmod dependency triggers a kernel build that fails mid-configure.
# If defconfig enabled any kernel modules, run the kernel configure step now
# (download source + generate .config) -- this is NOT a full kernel compile.
if grep -q 'CONFIG_PACKAGE_kmod-.*=y' .config 2>/dev/null; then
  echo "==> Kernel modules enabled in .config; preparing kernel source..."
  make package/kernel/linux/configure V=s 2>/dev/null || true
fi

# Fix permissions on any pre-staged SDK artifacts before any package compiles.
# Two issues: (a) files may be read-only, (b) ln without -f cannot overwrite
# an existing entry -- causing protoc-c symlink failures. Run this first so
# parallel pre-builds don't race against a read-only build_dir.
chmod -R u+w /home/builder/sdk/build_dir 2>/dev/null || true
find /home/builder/sdk/build_dir -name "protoc-c" -delete 2>/dev/null || true

# binutils-2.35.1 (in 21.02 feeds) is missing #include <limits.h> in
# libiberty/fibheap.c, which causes a LONG_MIN compile error on GCC 10+ host
# compilers.  It is pulled in as a dependency when openssl is compiled.
#
# The SDK's aclocal omits libtool.m4; copy the system's (2.4.6) so autoreconf
# succeeds for packages like binutils-2.35.1 that don't bundle their own.
# Then patch the SDK's ltmain.sh to also claim version 2.4.6: libtoolize copies
# ltmain.sh into each package during autoreconf, and configure generates the
# package's libtool script from it.  If ltmain.sh says VERSION='2.4' but
# libtool.m4 says 2.4.6, the generated script fails the version-match check at
# compile time.  Patching ltmain.sh to 2.4.6 makes both sides agree.
for _m4 in libtool.m4 ltoptions.m4 ltversion.m4 ltsugar.m4; do
  [ -f /usr/share/aclocal/\$_m4 ] && \
    cp /usr/share/aclocal/\$_m4 staging_dir/host/share/aclocal/ 2>/dev/null || true
done
# The SDK's ltmain.sh values are unquoted (21.02: VERSION=2.4,
# package_revision=1.3293), so match any value. Take the target values from the
# host ltversion.m4 we just copied in (2.4.6 on bullseye, 2.4.7 on bookworm) so
# both sides agree whatever the base image is.
_ltver=/usr/share/aclocal/ltversion.m4
if [ -f "\$_ltver" ]; then
  _mv=\$(sed -n "s/.*macro_version='\\([^']*\\)'.*/\\1/p" "\$_ltver" | head -1)
  _mr=\$(sed -n "s/.*macro_revision='\\([^']*\\)'.*/\\1/p" "\$_ltver" | head -1)
  for _ltmain in \$(find staging_dir/host -name "ltmain.sh" 2>/dev/null); do
    sed -i -e "s/^VERSION=.*/VERSION=\$_mv/" \
           -e "s/^package_revision=.*/package_revision=\$_mr/" "\$_ltmain"
    echo "==> patched \$_ltmain to libtool \$_mv (\$_mr)"
  done
fi

make package/feeds/base/binutils/prepare V=s 2>/dev/null || true
find build_dir -path "*binutils-2.35*/libiberty/fibheap.c" \
  -exec sed -i '1i #include <limits.h>' {} \; 2>/dev/null || true

# Pre-build deps that must be staged before ZET's cmake configure/compile runs:
# - openssl:   SDK tarball does not pre-stage OpenSSL dev headers; both headers
#              and libssl.a/libcrypto.a are needed for static-link OpenSSL build
# - libuv:     tlsuv calls pkg_check_modules(libuv REQUIRED) unconditionally
# - libsodium: unofficial-sodium shim uses find_library to locate libsodium.a
make package/openssl/compile V=s -j"\$(nproc)"
# The compile step stages 'libopenssl' (dev/staging pkg) into pkginfo but not
# 'libopenssl3' (runtime pkg). The provide-check reads pkginfo/*.provides to
# map libssl.so.3/libcrypto.so.3 to a package name, finds 'libopenssl', but
# our DEPENDS declares '+libopenssl3' -- mismatch. Register libopenssl3 as the
# runtime provider so the check resolves correctly.
PKGINFO=\$(find staging_dir/target-*/pkginfo -maxdepth 0 -type d 2>/dev/null | head -1)
if [ -n "\$PKGINFO" ] && ls bin/packages/*/base/libopenssl3_*.ipk 2>/dev/null | grep -q .; then
  # libopenssl3 (24.10.x runtime pkg) was built but only 'libopenssl' (dev pkg)
  # is staged in pkginfo. The provide-check uses pkginfo to map libssl.so.3 to
  # a package name; register libopenssl3 as the runtime provider so it resolves.
  # On 21.02, libopenssl3 does not exist; this block is skipped entirely.
  printf 'libssl.so.3\nlibcrypto.so.3\n' > "\$PKGINFO/libopenssl3.provides"
fi
make package/libuv/compile V=s -j"\$(nproc)"

# libsodium-1.0.18 uses autotools+libtool. autoreconf (run during prepare) uses
# system libtool.m4 (2.4.6) from our SDK aclocal dir, so autoconf embeds
# macro_version='2.4.6' in the generated configure script. configure then runs
# config.status which substitutes macro_version='2.4.6' into the generated
# libtool script. The SDK's ltmain.sh hardcodes VERSION=2.4 -- the
# version-check in the generated libtool script fires fatally on every .lo
# compile. Fix: run configure as a separate step (creates .configured stamp),
# patch the generated libtool script directly, then compile (which sees the
# .configured stamp and skips straight to make).
make package/libsodium/configure V=s 2>/dev/null || true
# Generated libtool scripts write these values unquoted (macro_version=2.4.6),
# so match optional quotes, and copy the script's own VERSION/package_revision
# in rather than hardcoding -- the check only needs the two sides to agree.
for _lt in \$(find build_dir -path "*libsodium-*/libtool" -name libtool -type f); do
  _v=\$(sed -n "s/^VERSION=['\"]\\{0,1\\}\\([^'\"]*\\).*/\\1/p" "\$_lt" | head -1)
  _r=\$(sed -n "s/^package_revision=['\"]\\{0,1\\}\\([^'\"]*\\).*/\\1/p" "\$_lt" | head -1)
  echo "==> patching \$_lt: macro_version=\$_v macro_revision=\$_r"
  sed -i \
    -e "s/^macro_version=.*/macro_version=\$_v/" \
    -e "s/^macro_revision=.*/macro_revision=\$_r/" \
    "\$_lt"
done
make package/libsodium/compile V=s -j"\$(nproc)"

# Remove libsodium shared-lib symlinks from staging so cmake's find_library
# (called by the unofficial-sodium cmake shim with SUFFIXES=".a") cannot fall
# through to the .so.  Without this, pkg-config or a secondary find_library
# call picks up libsodium.so and adds it as a NEEDED entry; the resulting
# binary links against libsodium.so.26 which is ABI-incompatible with the
# libsodium.so.23 shipped on 21.02-based devices.  The .a stays in staging
# so ZET can static-link it.
find staging_dir/target-*/usr/lib -name "libsodium.so*" -delete 2>/dev/null || true

make package/$PACKAGE/compile V=s -j1

# Copy only packages from our local feed. The full bin/ tree contains
# every base/kernel/firmware package the SDK built as a side effect --
# none of that belongs in the release output.
mkdir -p /out
find bin/packages/*/local/ -name "*.ipk" -print -exec cp {} /out/ \;
EOF

# mktemp creates the file mode 0600 owned by the host user. The SDK image
# runs the inner script as the unprivileged 'builder' user (uid 1000), and
# on Linux Docker the host uid is preserved -- so a 0600 file owned by
# host uid 1001 (typical CI runner) is unreadable to container uid 1000.
# Make it world-readable. The contents are not secret.
chmod 0644 "$TMP_INNER"

echo "==> Running build in container"
docker run --rm \
  -v "$FEED_PATH:/feed:ro" \
  -v "$OUT_DIR:/out" \
  -v "$TMP_INNER:/tmp/build-inner.sh:ro" \
  "$IMAGE_TAG" \
  bash /tmp/build-inner.sh

echo "==> Produced .ipk(s):"
ls -la "$OUT_DIR"/*.ipk
