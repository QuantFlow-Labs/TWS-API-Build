# Chain-loads the vcpkg toolchain file from wherever vcpkg lives on this
# machine, in this order:
#   1. -DTWSAPI_VCPKG_CHAIN=<path>
#   2. $ENV{VCPKG_ROOT}/scripts/buildsystems/vcpkg.cmake
#   3. <sourceDir>/vcpkg/scripts/buildsystems/vcpkg.cmake
#   4. C:/vcpkg/scripts/buildsystems/vcpkg.cmake
# Used as the preset toolchainFile so presets stay machine-independent
# (preset toolchainFile does not allow $env{} macro expansion).

set(_vcpkg_tc "")
if(DEFINED TWSAPI_VCPKG_CHAIN AND EXISTS "${TWSAPI_VCPKG_CHAIN}")
    set(_vcpkg_tc "${TWSAPI_VCPKG_CHAIN}")
elseif(DEFINED ENV{VCPKG_ROOT} AND EXISTS "$ENV{VCPKG_ROOT}/scripts/buildsystems/vcpkg.cmake")
    set(_vcpkg_tc "$ENV{VCPKG_ROOT}/scripts/buildsystems/vcpkg.cmake")
elseif(EXISTS "${CMAKE_SOURCE_DIR}/vcpkg/scripts/buildsystems/vcpkg.cmake")
    set(_vcpkg_tc "${CMAKE_SOURCE_DIR}/vcpkg/scripts/buildsystems/vcpkg.cmake")
elseif(EXISTS "C:/vcpkg/scripts/buildsystems/vcpkg.cmake")
    set(_vcpkg_tc "C:/vcpkg/scripts/buildsystems/vcpkg.cmake")
endif()

if(_vcpkg_tc)
    message(STATUS "vcpkg-chain: including ${_vcpkg_tc}")
    include("${_vcpkg_tc}")
else()
    message(WARNING "vcpkg-chain: no vcpkg toolchain found (set VCPKG_ROOT or -DTWSAPI_VCPKG_CHAIN=...)")
endif()
