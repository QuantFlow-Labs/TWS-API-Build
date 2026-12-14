# TWS-API-Build — superproject
#
# Builds the Interactive Brokers TWS API C++ client library (twsapi) and the
# Intel BID decimal library (bid) from vendored, versioned sources:
#
#   vendor/tws-api/<version>/     raw IBKR drop + our CMake overlay (see patches/)
#   third_party/IntelRDFPMathLib/ Intel BID sources (LIBRARY/)
#
# Select the TWS API version with -DTWSAPI_VERSION=<version> or a preset
# (see CMakePresets.json). Linkage (shared/static) follows BUILD_SHARED_LIBS.
cmake_minimum_required(VERSION 3.16)
project(TwsApiBuild LANGUAGES C CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

# --- Select vendor version -------------------------------------------------
set(TWSAPI_VERSION "1050.02" CACHE STRING "TWS API version under vendor/tws-api/")
set(TWSAPI_VENDOR_DIR "${CMAKE_SOURCE_DIR}/vendor/tws-api/${TWSAPI_VERSION}"
    CACHE PATH "Directory of the selected IBKR vendor drop")
if(NOT EXISTS "${TWSAPI_VENDOR_DIR}/source/cppclient/client/EClient.h")
    message(FATAL_ERROR
        "TWS API vendor drop '${TWSAPI_VERSION}' not found at ${TWSAPI_VENDOR_DIR}. "
        "Drop the extracted IBKR package there (see scripts/new-tws-version.ps1) "
        "or select another version with -DTWSAPI_VERSION=<version>.")
endif()

# Package version for twsapiConfigVersion.cmake: prefer the drop's own
# API_VersionNum.txt ("API_Version=1050.02") over the folder name.
set(TWSAPI_PACKAGE_VERSION "${TWSAPI_VERSION}")
if(EXISTS "${TWSAPI_VENDOR_DIR}/API_VersionNum.txt")
    file(STRINGS "${TWSAPI_VENDOR_DIR}/API_VersionNum.txt" _version_line REGEX "API_Version=")
    if(_version_line MATCHES "API_Version=([0-9.]+)")
        set(TWSAPI_PACKAGE_VERSION "${CMAKE_MATCH_1}")
    endif()
endif()
message(STATUS "TWS-API-Build: TWS API ${TWSAPI_PACKAGE_VERSION} from ${TWSAPI_VENDOR_DIR}")

# --- Intel BID library (standalone package + twsapi dependency) -----------
option(TWSAPI_BUILD_BID "Build the Intel BID library from vendored sources" ON)
if(TWSAPI_BUILD_BID)
    include("${CMAKE_SOURCE_DIR}/cmake/build-bid.cmake")
endif()

# --- TWS API library (overlay CMakeLists inside the vendor drop) ----------
add_subdirectory("${TWSAPI_VENDOR_DIR}")
