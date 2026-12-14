# C++ TWS API Client
#
# Copyright (C) 2013-2026  Interactive Brokers LLC
#
# This program is free software: you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
# GNU General Public License for more details.
#
# You should have received a copy of the GNU General Public License
# along with this program. If not, see <https://www.gnu.org/licenses/>.

# TWS-API-Build overlay: see vendor/tws-api/1050.02/CMakeLists.txt. The `bid`
# target from third_party/IntelRDFPMathLib is preferred; a prebuilt libbid
# under third_party/libbid/ is the fallback.

file(GLOB SOURCES "*.cpp")
file(GLOB HEADERS "*.h")
set(twsapi_VERSION ${TWSAPI_PACKAGE_VERSION})

find_package(Protobuf REQUIRED)
find_package(Threads REQUIRED)

# Protobuf sources: vendored gencode (Windows, Protobuf 5.29.5) by default;
# regenerate into the build tree when TWSAPI_GEN_PROTOBUF is ON (default on
# Linux, where the vendored Windows gencode may not match the platform
# protobuf). Regeneration uses source/proto/*.proto as the source of truth.
if(CMAKE_SYSTEM_NAME STREQUAL "Linux")
    set(_twsapi_gen_default ON)
else()
    set(_twsapi_gen_default OFF)
endif()
option(TWSAPI_GEN_PROTOBUF "Regenerate protobuf C++ code into the build tree" ${_twsapi_gen_default})

if(TWSAPI_GEN_PROTOBUF)
    set(_protoc "")
    if(TARGET protobuf::protoc)
        get_target_property(_protoc protobuf::protoc IMPORTED_LOCATION_RELEASE)
        if(NOT _protoc)
            get_target_property(_protoc protobuf::protoc IMPORTED_LOCATION)
        endif()
    endif()
    if(NOT _protoc AND Protobuf_PROTOC_EXECUTABLE)
        set(_protoc "${Protobuf_PROTOC_EXECUTABLE}")
    endif()
    if(NOT _protoc)
        find_program(_protoc NAMES protoc
            PATHS "${VCPKG_INSTALLED_DIR}/${VCPKG_TARGET_TRIPLET}/tools/protobuf"
                  "${VCPKG_INSTALLED_DIR}/x64-windows/tools/protobuf"
            NO_DEFAULT_PATH)
    endif()
    if(NOT _protoc)
        find_program(_protoc NAMES protoc REQUIRED)
    endif()
    get_filename_component(_proto_dir "${CMAKE_CURRENT_SOURCE_DIR}/../../../proto" ABSOLUTE)
    set(TWSAPI_PROTO_GEN_DIR "${CMAKE_BINARY_DIR}/proto-gen")
    file(MAKE_DIRECTORY "${TWSAPI_PROTO_GEN_DIR}")
    file(GLOB _proto_files "${_proto_dir}/*.proto")
    set(_proto_names "")
    foreach(_p IN LISTS _proto_files)
        get_filename_component(_pn "${_p}" NAME)
        list(APPEND _proto_names "${_pn}")
    endforeach()
    message(STATUS "twsapi: regenerating protobuf code with ${_protoc} (${_proto_names} count=${_proto_files})")
    execute_process(
        COMMAND "${_protoc}" --cpp_out="${TWSAPI_PROTO_GEN_DIR}" --proto_path=. ${_proto_names}
        WORKING_DIRECTORY "${_proto_dir}"
        COMMAND_ERROR_IS_FATAL ANY)
    file(GLOB PB_SOURCES "${TWSAPI_PROTO_GEN_DIR}/*.pb.cc")
    file(GLOB PB_HEADERS "${TWSAPI_PROTO_GEN_DIR}/*.pb.h")
    set(TWSAPI_PROTO_INCLUDE_DIR "${TWSAPI_PROTO_GEN_DIR}")
else()
    file(GLOB PB_SOURCES "protobuf/*.cc")
    file(GLOB PB_HEADERS "protobuf/*.h")
    set(TWSAPI_PROTO_INCLUDE_DIR "${CMAKE_CURRENT_SOURCE_DIR}/protobuf")
endif()

# Library type follows BUILD_SHARED_LIBS (ON = shared, OFF/unset = static).
# Use separate build trees for shared and static installs.
add_library(twsapi ${SOURCES} ${PB_SOURCES})
add_library(twsapi::twsapi ALIAS twsapi)

target_link_libraries(twsapi PUBLIC protobuf::libprotobuf Threads::Threads)
# On Windows (including MinGW), link against Winsock 2
if( WIN32 )
    target_link_libraries( twsapi
        PUBLIC
        ws2_32
    )
endif()

# Intel BID decimal library (__bid64_* used by Decimal.cpp): prefer the
# from-source `bid` target; fall back to a prebuilt library in third_party/.
if(TARGET bid)
    target_link_libraries(twsapi PRIVATE bid)
else()
    find_library(TWSAPI_BID_LIBRARY
        NAMES bid libbid
        PATHS "${CMAKE_SOURCE_DIR}/third_party/libbid/x64"
              "${CMAKE_SOURCE_DIR}/third_party/libbid"
    )
    if(NOT TWSAPI_BID_LIBRARY)
        message(FATAL_ERROR
            "Intel BID library not found: neither the `bid` target (vendored sources in "
            "third_party/IntelRDFPMathLib) nor a prebuilt libbid in third_party/libbid. "
            "See AGENTS.md / README.md.")
    endif()
    message(STATUS "twsapi: using prebuilt BID library ${TWSAPI_BID_LIBRARY}")
    target_link_libraries(twsapi PRIVATE "${TWSAPI_BID_LIBRARY}")
endif()

target_include_directories(twsapi PUBLIC
    "$<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}>"
    "$<BUILD_INTERFACE:${TWSAPI_PROTO_INCLUDE_DIR}>"
    "$<INSTALL_INTERFACE:include/twsapi>"
)

if( MSVC )
    target_compile_options( twsapi PRIVATE /W3 )
else()
    target_compile_options( twsapi PRIVATE -Wall -Wextra -pedantic -Wno-unused-parameter )
endif()

# Windows DLL exports/imports via platformspecific.h (TWSAPIDLLEXP).
# Static builds define neither macro. MinGW uses the same __declspec path.
if( WIN32 AND BUILD_SHARED_LIBS )
    target_compile_definitions( twsapi PRIVATE TWSAPI_BUILDING_DLL )
    target_compile_definitions( twsapi INTERFACE TWSAPI_USING_DLL )
endif()

set_target_properties(twsapi
    PROPERTIES
    PREFIX "lib"
    DEBUG_POSTFIX "d"
    POSITION_INDEPENDENT_CODE ON
    LIBRARY_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/lib"
    ARCHIVE_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/lib"
    RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/bin"
    PUBLIC_HEADER "${HEADERS}"
)
install(TARGETS twsapi EXPORT twsapi-targets
    ARCHIVE DESTINATION lib
    LIBRARY DESTINATION lib
    RUNTIME DESTINATION bin
    PUBLIC_HEADER DESTINATION include/twsapi
    INCLUDES DESTINATION include/twsapi)
install(FILES ${PB_HEADERS} DESTINATION include/twsapi)
