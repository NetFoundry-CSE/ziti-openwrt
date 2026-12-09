#
# Copyright (C) 2026 OpenZiti contributors
#
# This is free software, licensed under the Apache License, Version 2.0.
#

include $(TOPDIR)/rules.mk

PKG_NAME:=ziti-edge-tunnel
PKG_VERSION:=1.22.1
PKG_RELEASE:=1

# ziti-sdk-c version pinned by ziti-tunnel-sdk-c at PKG_VERSION.
# See ZITI_SDK_VERSION in upstream CMakeLists.txt; tools/check-upstream-versions.sh
# updates it together with PKG_VERSION.
ZITI_SDK_C_VERSION:=1.22.1

PKG_SOURCE:=$(PKG_NAME)-$(PKG_VERSION).tar.gz
PKG_SOURCE_URL:=https://codeload.github.com/openziti/ziti-tunnel-sdk-c/tar.gz/refs/tags/v$(PKG_VERSION)?
PKG_SOURCE_SUBDIR:=ziti-tunnel-sdk-c-$(PKG_VERSION)
# sha256 of the codeload source tarball at refs/tags/v$(PKG_VERSION).
PKG_HASH:=803561ea56cb464c47e62a970a99aeb7a5a9727a662392031e0b9b14e2b88ad6

PKG_MAINTAINER:=OpenZiti contributors <developers@openziti.org>
PKG_LICENSE:=Apache-2.0
PKG_LICENSE_FILES:=LICENSE

PKG_BUILD_DIR:=$(BUILD_DIR)/ziti-tunnel-sdk-c-$(PKG_VERSION)
PKG_BUILD_PARALLEL:=1
PKG_USE_MIPS16:=0

# Build-only dep: tlsuv (vendored inside ZET) calls find_package(llhttp).
# llhttp lives as a sibling package in this feed; this declaration causes
# the SDK to build+stage it before our cmake configure runs.
#
# openssl is build-only: ZET links libssl.a/libcrypto.a statically (see
# OPENSSL_USE_STATIC_LIBS below), so the package has no runtime libopenssl
# dependency and runs on firmware with a different OpenSSL (e.g. GL.iNet
# firmware on OpenWrt 21.02, which ships OpenSSL 1.1).
PKG_BUILD_DEPENDS:=llhttp stc openssl

CMAKE_INSTALL:=1

include $(INCLUDE_DIR)/package.mk
include $(INCLUDE_DIR)/cmake.mk

define Package/ziti-edge-tunnel
  SECTION:=net
  CATEGORY:=Network
  SUBMENU:=VPN
  TITLE:=OpenZiti edge tunneler (ZET)
  URL:=https://openziti.io/
  DEPENDS:=+libuv +libsodium +zlib +libjson-c +libprotobuf-c +libpcap +llhttp +libatomic +kmod-tun +ip-full +ca-bundle
endef

define Package/ziti-edge-tunnel/description
  ziti-edge-tunnel is the C tunneler from openziti/ziti-tunnel-sdk-c.
  It hosts and dials OpenZiti services and exposes them locally via a tun
  device, providing transparent zero-trust connectivity. State and enrolled
  identities live under /etc/ziti/ on overlay so they survive reboots.
endef

define Package/ziti-edge-tunnel/conffiles
/etc/config/ziti
/etc/ziti/identities/
endef

# Favor system libs over the upstream's vendored copies. Build only the
# tunneler binary, not tests/samples. TLSUV_TLSLIB selects the TLS backend;
# we pick openssl because OpenWRT's mbedtls is built without debug
# symbols (e.g. mbedtls_debug_set_threshold) that tlsuv's mbedtls engine
# references unconditionally -- causing link errors. Community NetFoundry
# scripts also use openssl for the same reason. Footprint hit is
# acceptable on aarch64/x86_64 targets we support.
CMAKE_OPTIONS += \
	-DCMAKE_BUILD_TYPE=Release \
	-DTLSUV_TLSLIB=openssl \
	-DUSE_OPENSSL=ON \
	-DUSE_MBEDTLS=OFF \
	-DBUILD_DIST_PACKAGES=OFF \
	-DBUILD_TESTS=OFF \
	-DEXCLUDE_PROGRAMS=OFF \
	-DHAVE_LIBUV=ON \
	-DHAVE_LIBSODIUM=ON \
	-DZITI_TUNNEL_BUILD_TESTS=OFF \
	-DDISABLE_SEMVER_VERIFICATION=ON \
	-Dunofficial-sodium_DIR=$(PKG_BUILD_DIR)/.cmake-shims/unofficial-sodium \
	-DDISABLE_LIBSYSTEMD_FEATURE=ON \
	-DOPENSSL_USE_STATIC_LIBS=ON \
	-DGIT_VERSION=v$(PKG_VERSION)-0-g0000000 \
	-DFETCHCONTENT_SOURCE_DIR_ZITI-SDK-C=/tmp/ziti-sdk-c-$(ZITI_SDK_C_VERSION) \
	-DFETCHCONTENT_UPDATES_DISCONNECTED=ON

# Drop the vcpkg-name shim into the source tree before cmake configure
# runs. It re-exports OpenWRT's libsodium under the "unofficial-sodium"
# CMake target name that ziti-sdk-c expects.
define Build/Configure
	mkdir -p $(PKG_BUILD_DIR)/.cmake-shims/unofficial-sodium
	$(CP) ./files/cmake-shims/unofficial-sodium/unofficial-sodiumConfig.cmake \
		$(PKG_BUILD_DIR)/.cmake-shims/unofficial-sodium/
	# Write the real version tag to version.txt before cmake runs. The tarball's
	# version.txt contains an unexpanded git-archive $Format placeholder; cmake
	# reads it, fails to parse it, then falls back to git-describe which has no
	# .git in the build container and returns empty ("." version). Overwriting
	# with the plain tag lets cmake take the clean file-read path without needing
	# GIT_VERSION, which otherwise causes cmake to concatenate semver+tag and
	# produce the duplicated "v1.15.1.v1.15.1" string.
	echo "v$(PKG_VERSION)" > $(PKG_BUILD_DIR)/version.txt
	# Pre-stage the ziti-sdk-c sub-dependency (pinned to $(ZITI_SDK_C_VERSION) by
	# upstream) so we control version.txt before cmake reads it.  cmake's
	# FetchContent would normally git-clone the repo; in the SDK build container
	# the shallow clone has no annotated-tag metadata and git-describe fails,
	# causing cmake to fall back to version.txt which contains an unexpanded
	# $Format: git-archive placeholder.  FETCHCONTENT_SOURCE_DIR_ZITI-SDK-C
	# (set in CMAKE_OPTIONS) tells cmake to use this pre-staged directory
	# directly, skipping the clone entirely.
	mkdir -p /tmp/ziti-sdk-c-$(ZITI_SDK_C_VERSION)
	[ -f /tmp/ziti-sdk-c-$(ZITI_SDK_C_VERSION)/CMakeLists.txt ] || { \
		wget -q -O /tmp/ziti-sdk-c-$(ZITI_SDK_C_VERSION).tar.gz \
			"https://github.com/openziti/ziti-sdk-c/archive/refs/tags/$(ZITI_SDK_C_VERSION).tar.gz" && \
		tar -xzf /tmp/ziti-sdk-c-$(ZITI_SDK_C_VERSION).tar.gz \
			-C /tmp/ziti-sdk-c-$(ZITI_SDK_C_VERSION) --strip-components=1 && \
		rm -f /tmp/ziti-sdk-c-$(ZITI_SDK_C_VERSION).tar.gz; \
	}
	printf '$(ZITI_SDK_C_VERSION)\nHEAD\n0000000\n' \
		> /tmp/ziti-sdk-c-$(ZITI_SDK_C_VERSION)/version.txt
	$(call Build/Configure/Default)
	# uv_thread_setname was added in libuv 1.47.0; OpenWRT feeds ship an older
	# libuv. Thread naming is a debug aid only; removing the call is safe.
	find $(PKG_BUILD_DIR) -path "*_deps/ziti-sdk-c-src/library/zitilib/daemon.c" \
		-exec sed -i '/uv_thread_setname/d' {} \;
endef

# The upstream tree installs the binary as ziti-edge-tunnel under bin/.
define Package/ziti-edge-tunnel/install
	$(INSTALL_DIR) $(1)/usr/bin
	$(INSTALL_BIN) $(PKG_INSTALL_DIR)/usr/bin/ziti-edge-tunnel $(1)/usr/bin/ziti-edge-tunnel

	$(INSTALL_DIR) $(1)/usr/sbin
	$(INSTALL_BIN) ./files/usr/sbin/ziti-enroller $(1)/usr/sbin/ziti-enroller

	$(INSTALL_DIR) $(1)/etc/init.d
	$(INSTALL_BIN) ./files/etc/init.d/ziti-edge-tunnel $(1)/etc/init.d/ziti-edge-tunnel
	$(INSTALL_BIN) ./files/etc/init.d/ziti-guard $(1)/etc/init.d/ziti-guard
	$(INSTALL_BIN) ./files/etc/init.d/ziti-enroller $(1)/etc/init.d/ziti-enroller

	$(INSTALL_DIR) $(1)/usr/libexec
	$(INSTALL_BIN) ./files/usr/libexec/ziti-boot-guard $(1)/usr/libexec/ziti-boot-guard

	$(INSTALL_DIR) $(1)/etc/config
	$(INSTALL_CONF) ./files/etc/config/ziti $(1)/etc/config/ziti

	$(INSTALL_DIR) $(1)/etc/ziti
	$(INSTALL_DIR) $(1)/etc/ziti/identities
endef

define Package/ziti-edge-tunnel/postinst
#!/bin/sh
[ -n "$${IPKG_INSTROOT}" ] && exit 0
chmod 0700 /etc/ziti/identities 2>/dev/null

# Always-on resilience watchdog: enable + start so full-tunnel mode can never
# black-hole the wifi indefinitely (it falls open when the tunnel stops carrying
# data). Safe in split mode / when ZET is stopped (it idles).
if [ -x /etc/init.d/ziti-guard ]; then
	/etc/init.d/ziti-guard enable 2>/dev/null
	/etc/init.d/ziti-guard start 2>/dev/null
fi

# Create the 'ziti' system group if missing. ZET expects it to exist
# for its IPC socket server (`tunnel_status` etc); without it the
# server is disabled and the LuCI Status tab cannot query live state.
# BusyBox lacks groupadd, so append to /etc/group directly using a
# free system-range gid.
if ! grep -q '^ziti:' /etc/group; then
	gid=900
	while grep -q ":$${gid}:" /etc/group; do
		gid=$$((gid + 1))
		[ $${gid} -ge 1000 ] && break
	done
	echo "ziti:x:$${gid}:" >> /etc/group
fi

# Drop-in enrollment: ziti-enroller enrolls any *.jwt placed in
# /etc/ziti/identities and starts or reloads the tunnel afterwards.
# Whether ziti-edge-tunnel itself starts at boot is left to its own
# autostart setting.
if [ -x /etc/init.d/ziti-enroller ]; then
	/etc/init.d/ziti-enroller enable 2>/dev/null
	/etc/init.d/ziti-enroller start 2>/dev/null
fi

exit 0
endef

$(eval $(call BuildPackage,ziti-edge-tunnel))
