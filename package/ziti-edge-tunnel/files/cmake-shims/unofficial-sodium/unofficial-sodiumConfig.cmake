# Shim for vcpkg's "unofficial-sodium" CMake port name.
# OpenZiti's ziti-sdk-c calls find_package(unofficial-sodium CONFIG REQUIRED)
# which is a vcpkg convention; OpenWRT ships plain "libsodium".
#
# Forces static linking (.a) because libsodium soname varies across firmware:
# so.23 on OpenWRT 21.02 (libsodium 1.0.18), so.26 on 24.10.x (1.0.20).

if(TARGET unofficial-sodium::sodium)
    return()
endif()

# Restrict suffixes to .a only so find_library cannot pick up the shared lib.
# Default CMAKE_FIND_LIBRARY_SUFFIXES on Linux is ".so;.a", which finds the
# shared lib first; we need static here for cross-firmware ABI stability.
set(_saved_suffixes "${CMAKE_FIND_LIBRARY_SUFFIXES}")
set(CMAKE_FIND_LIBRARY_SUFFIXES ".a")
find_library(SODIUM_LIB NAMES sodium REQUIRED)
set(CMAKE_FIND_LIBRARY_SUFFIXES "${_saved_suffixes}")

find_path(SODIUM_INCLUDE_DIR NAMES sodium.h PATH_SUFFIXES sodium REQUIRED)

add_library(unofficial-sodium::sodium STATIC IMPORTED GLOBAL)
set_target_properties(unofficial-sodium::sodium PROPERTIES
    IMPORTED_LOCATION "${SODIUM_LIB}"
    INTERFACE_INCLUDE_DIRECTORIES "${SODIUM_INCLUDE_DIR}"
)

set(unofficial-sodium_FOUND TRUE)
