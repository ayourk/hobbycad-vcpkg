# libslvshc: the HobbyCAD fork of SolveSpace's constraint solver library.
# Fork: https://github.com/ayourk/solvespace (upstream: solvespace/solvespace)
#
# Replaces the libslvs port (3.2p1, SolveSpace master plus the HobbyCAD
# series in a PPA orig tarball) from the fork's 3.3hc release on. The source
# is the fork's own release tarball, which carries its version and commit in
# CMakeLists.txt; it is the same file as the PPA's slvshc orig.
#
# A library-only build needs nothing vendored beyond Eigen, which comes from
# vcpkg: zlib, libpng, FreeType, pixman, cairo and ANGLE are configured only
# for SolveSpace's GUI and command line, and mimalloc only when the
# temporary heap is not C++17's (the fork's default since 3.2p1's 0031).

set(VERSION 3.3hc.2026.12.01)

vcpkg_download_distfile(ARCHIVE
    URLS "https://github.com/ayourk/solvespace/releases/download/v${VERSION}/solvespace-${VERSION}.tar.xz"
    FILENAME "solvespace-${VERSION}.tar.xz"
    SHA512 d86ef03c6c68a57a8b685bcc566d388aba0e9da51bb71214af419e7dbb7a5d23098faf19e6094a84bde765dc2ce79b91f880cab97a578d7891975fa1f8e48d57
)

vcpkg_extract_source_archive(
    SOURCE_PATH
    ARCHIVE "${ARCHIVE}"
)

# Library type follows the triplet. The fork declares add_library(slvs
# SHARED); HobbyCAD's Windows and macOS builds are static by design
# (x64-windows-static-md, *-osx-static), so on a static triplet the target
# becomes STATIC and defines STATIC_LIB. A dynamic triplet installs the DLL
# to bin/ through the fork's own RUNTIME destination.
if(VCPKG_LIBRARY_LINKAGE STREQUAL "static")
    vcpkg_replace_string("${SOURCE_PATH}/src/slvs/CMakeLists.txt"
        "add_library(slvs SHARED)"
        "add_library(slvs STATIC)\ntarget_compile_definitions(slvs PUBLIC STATIC_LIB)")
endif()

# The CRT follows the triplet. The fork forces /MT on MSVC through
# CMAKE_USER_MAKE_RULES_OVERRIDE, right for SolveSpace's standalone
# executables and wrong here: x64-windows-static-md wants /MD, and a /MT
# library linked into an /MD program is an LNK2038 RuntimeLibrary mismatch.
foreach(_ovr c_flag_overrides.cmake cxx_flag_overrides.cmake)
    file(WRITE "${SOURCE_PATH}/cmake/${_ovr}"
        "# Neutralized by the vcpkg port: the triplet chooses the CRT.\n")
endforeach()

vcpkg_cmake_configure(
    SOURCE_PATH "${SOURCE_PATH}"
    OPTIONS
        -DENABLE_GUI=OFF
        -DENABLE_CLI=OFF
        -DENABLE_OPENMP=OFF
        -DENABLE_TESTS=OFF
        -DFORCE_VENDORED_Eigen3=OFF
    MAYBE_UNUSED_VARIABLES
        ENABLE_CLI
        ENABLE_OPENMP
)

vcpkg_cmake_install()

# The fork installs slvshc.pc and no CMake package config.
vcpkg_fixup_pkgconfig()

# On a static triplet the installed header must not declare dllimport:
# slvs.h keys that on STATIC_LIB, which consumers never define themselves.
if(VCPKG_LIBRARY_LINKAGE STREQUAL "static")
    vcpkg_replace_string("${CURRENT_PACKAGES_DIR}/include/slvshc/slvs.h"
        "#if defined(WIN32) && !defined(STATIC_LIB)"
        "#define STATIC_LIB 1 /* vcpkg static triplet: no dllimport */\n#if defined(WIN32) && !defined(STATIC_LIB)")
endif()

file(REMOVE_RECURSE "${CURRENT_PACKAGES_DIR}/debug/include")

file(INSTALL "${CMAKE_CURRENT_LIST_DIR}/usage"
     DESTINATION "${CURRENT_PACKAGES_DIR}/share/${PORT}")
vcpkg_install_copyright(FILE_LIST "${SOURCE_PATH}/COPYING.txt")
