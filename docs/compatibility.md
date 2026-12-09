# Compatibility matrix

Three packages, three different reusability stories.

## ziti-router -- universal

Static Go binary built with `CGO_ENABLED=0` from openziti/ziti source. Zero dynamic dependencies.
Runs on any aarch64-musl or x86_64-musl OpenWRT 23.05 or later, vanilla or QSDK.

## luci-app-ziti -- universal (arch-independent)

Plain JS views + UCI + rpcd shell backend. `Architecture: all`. Requires `luci-base` 23.05 or
later (older LuCI lacks the JS-view runtime).

## ziti-edge-tunnel + llhttp9 -- arch-tag locked

C package, dynamically linked. `opkg` matches packages to devices by exact architecture *label*.
The same binary will run on any compatible aarch64 chip, but `opkg` refuses to install when the
tag does not match what `opkg print-architecture` reports.

### Tags shipped today

| Arch tag | Devices | Source |
|---|---|---|
| `aarch64_cortex-a53` | mvebu Cortex-A53 (GL-MV1000, NanoPi R2S, FriendlyELEC NEO3, ESPRESSObin, MACCHIATObin) | Native build |
| `aarch64_cortex-a53_neon-vfpv4` | GL.iNet QSDK (GL-BE3600, GL-MT6000, GL-AXT1800) | Repacked control tag, same binary |
| `arm_cortex-a15_neon-vfpv4` | IPQ806x (Netgear R7800, other Krait 400 boards) | Native build (validated on an R7800, OpenWrt 24.10.5) |
| `x86_64` | OpenWRT x86_64 routers and VMs | Native build |
| `arm_cortex-a7_neon-vfpv4` | GL.iNet IPQ4018/4019 (GL-B1300, GL-AP1300, GL-S1300) | Native build (experimental, ZET + LuCI only) |
| `mipsel_24kc` | GL.iNet MT7621 (GL-MT1300, GL-AR750S, GL-X750, GL-AR300M v2) | Native build (experimental, ZET + LuCI only) |

The `_experimental_` tags are wired up but not yet validated on hardware. `ziti-router` is excluded on those
arches via `DEPENDS:=@(aarch64||x86_64)` -- the Go binary is too large for typical 16 MB flash budgets and the
self-built flow only cross-compiles arm64 + amd64.

### Could-work, not shipped yet

Same aarch64 family, ARMv8-A guarantees NEON, but our published feed has no per-tag subdir for them:

- `aarch64_generic`
- `aarch64_cortex-a72` (Raspberry Pi 4-class, ROCK Pi 4)
- `aarch64_cortex-a76` (Raspberry Pi 5, NanoPi R6S)

To add: extend `REPACK_TO_ARCH` in `.github/workflows/publish-feed.yml`. No rebuild required;
just rewrites the `Architecture:` line in the `.ipk` control file.

### Needs a separate build

Different ISA -- requires a per-target SDK and a full rebuild:

- 32-bit ARM (`arm_cortex-a9`, and other 32-bit ARM tags not listed above)
- MIPS, MIPSEL (`mips_24kc`, `mipsel_24kc`)
- riscv64

To add: extend the target table in `tools/build-sdk.sh` and the matrix in
`.github/workflows/publish-feed.yml`. Note: ziti-router on flash-constrained 32-bit devices is
borderline (the binary is ~19 MB).

## OpenWRT release-line compatibility

Packages are built with the OpenWRT 24.10.5 SDK. OpenSSL 3, libsodium and libuv are linked
statically. The binary loads only zlib, libjson-c5, libprotobuf-c, llhttp9 and libatomic1 (plus
libgcc and musl).

Verified on hardware with ZET 1.22.1:

- OpenWRT 24.10.5, `aarch64_cortex-a53` (GL-MT6000 on vanilla OpenWrt)
- OpenWRT 24.10.5, `arm_cortex-a15_neon-vfpv4` (Netgear R7800)
- GL.iNet firmware 4.9.2 on OpenWRT 21.02, `aarch64_cortex-a53` (GL MT7987). Because OpenSSL is
  static, the 24.10.5 package runs against the device's OpenSSL 1.1 userspace.

Earlier builds (ZET 1.18.1 and older, 23.05.5 SDK, shared OpenSSL) were verified on OpenWRT 23.05.5 and GL.iNet QSDK v12.5
(GL-BE3600).

Not supported:

- 32-bit ARM and MIPS devices on 21.02 or older firmware. 21.02 ships musl 1.1.24; 22.03 moved to
  musl 1.2, which uses a 64-bit `time_t` on 32-bit targets, so binaries from newer SDKs will not run
  on the older ABI. (22.03 itself is untested.)
- Building with the 21.02 SDK. Its OpenSSL 1.1 headers cannot build ZET 1.15 or later (tlsuv
  requires OpenSSL 3).
