# OpenWRT SDK build harness for openwrt-openziti.
#
# BASE_IMAGE controls the host distro. 24.10.x SDKs build fine on
# debian:bookworm-slim (GCC 12). 21.02.x SDK source packages (binutils-2.35.1
# etc.) are incompatible with GCC 12+ — use debian:bullseye-slim (GCC 10)
# for those builds. build-sdk.sh selects the right image automatically.
ARG BASE_IMAGE=debian:bookworm-slim
FROM ${BASE_IMAGE}

ARG OPENWRT_VERSION=24.10.5
ARG OPENWRT_TARGET=aarch64_cortex-a53
# Full SDK URL is supplied by the host build script -- it knows the
# target -> (subpath, filename) mapping. Default works for aarch64_cortex-a53
# in 24.10.5 via mvebu/cortexa53.
ARG OPENWRT_SDK_URL=https://downloads.openwrt.org/releases/24.10.5/targets/mvebu/cortexa53/openwrt-sdk-24.10.5-mvebu-cortexa53_gcc-13.3.0_musl.Linux-x86_64.tar.zst

ENV DEBIAN_FRONTEND=noninteractive

# Debian 11 (bullseye) LTS ended Aug 2026 and its packages moved to
# archive.debian.org; the stock deb.debian.org sources now 404. Repoint apt
# at the archive when building on bullseye (used for 21.02 SDKs).
RUN if grep -q 'VERSION_CODENAME=bullseye' /etc/os-release; then \
      printf '%s\n' \
        'deb http://archive.debian.org/debian bullseye main' \
        'deb http://archive.debian.org/debian bullseye-updates main' \
        'deb http://archive.debian.org/debian-security bullseye-security main' \
        > /etc/apt/sources.list && \
      rm -f /etc/apt/sources.list.d/*.sources && \
      echo 'Acquire::Check-Valid-Until "false";' > /etc/apt/apt.conf.d/99archive; \
    fi

RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    libncurses-dev \
    zlib1g-dev \
    gawk \
    git \
    gettext \
    libssl-dev \
    xsltproc \
    rsync \
    wget \
    unzip \
    python3 \
    python3-distutils \
    python3-setuptools \
    file \
    ca-certificates \
    sudo \
    swig \
    time \
    zstd \
    libtool \
 && rm -rf /var/lib/apt/lists/*

# Non-root build user (OpenWRT SDK refuses to build as root).
RUN useradd -m -u 1000 -s /bin/bash builder \
 && echo "builder ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/builder

USER builder
WORKDIR /home/builder

# Re-declare the args we actually use after the USER switch so they remain in scope.
ARG OPENWRT_VERSION
ARG OPENWRT_TARGET
ARG OPENWRT_SDK_URL

ENV OPENWRT_VERSION=${OPENWRT_VERSION}
ENV OPENWRT_TARGET=${OPENWRT_TARGET}
ENV OPENWRT_SDK_URL=${OPENWRT_SDK_URL}

RUN echo "Downloading SDK from: ${OPENWRT_SDK_URL}" \
 && wget -q -c --tries=10 --waitretry=10 --read-timeout=60 -O /tmp/sdk.tar "${OPENWRT_SDK_URL}" \
 && mkdir -p /home/builder/sdk \
 && case "${OPENWRT_SDK_URL}" in \
    *.tar.zst) tar --zstd -xf /tmp/sdk.tar -C /home/builder/sdk --strip-components=1 ;; \
    *.tar.xz)  tar xJf  /tmp/sdk.tar  -C /home/builder/sdk --strip-components=1 ;; \
    *.tar.gz)  tar xzf  /tmp/sdk.tar  -C /home/builder/sdk --strip-components=1 ;; \
    esac \
 && rm /tmp/sdk.tar \
 && chmod -R u+w /home/builder/sdk

# 21.02 SDKs ship host CMake 3.19.8, but llhttp 9.4 needs >= 3.25 and
# ZET / ziti-sdk-c / tlsuv need >= 3.22. Drop in the official CMake 3.31
# binary (still accepts the old cmake_minimum_required values in 21.02's own
# packages, unlike 4.x) and point the SDK's host cmake tools at it.
ARG CMAKE_VERSION=3.31.6
ARG CMAKE_SHA256=5a1133ff103c71eb5120e2cc3de922733e7d8a26a98ae716397e8676adb367bf
RUN case "${OPENWRT_VERSION}" in \
      21.*) \
        wget -q --tries=5 --read-timeout=60 -O /tmp/cmake.tar.gz \
          "https://github.com/Kitware/CMake/releases/download/v${CMAKE_VERSION}/cmake-${CMAKE_VERSION}-linux-x86_64.tar.gz" \
        && echo "${CMAKE_SHA256}  /tmp/cmake.tar.gz" | sha256sum -c - \
        && mkdir -p /home/builder/cmake \
        && tar xzf /tmp/cmake.tar.gz -C /home/builder/cmake --strip-components=1 \
        && rm /tmp/cmake.tar.gz \
        && for t in cmake ctest cpack; do \
             ln -sf /home/builder/cmake/bin/$t /home/builder/sdk/staging_dir/host/bin/$t; \
           done \
        && /home/builder/sdk/staging_dir/host/bin/cmake --version ;; \
    esac

WORKDIR /home/builder/sdk

# /feed is mounted at runtime and points at the repo's package/ directory.
# /out is the artifact extraction directory.
VOLUME ["/feed", "/out"]

CMD ["/bin/bash"]
