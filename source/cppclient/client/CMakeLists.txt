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

file(GLOB SOURCES "*.cpp")
file(GLOB HEADERS "*.h")
file(GLOB PB_SOURCES "protobuf/*.cc")
file(GLOB PB_HEADERS "protobuf/*.h")
set(twsapi_VERSION 1050.02)

# Library type follows BUILD_SHARED_LIBS (ON = shared, OFF/unset = static).
# Use separate build trees for shared and static installs.
add_library(twsapi ${SOURCES} ${PB_SOURCES})
add_library(twsapi::twsapi ALIAS twsapi)

find_package(Protobuf REQUIRED)
find_package(Threads REQUIRED)
target_link_libraries(twsapi PUBLIC protobuf::libprotobuf Threads::Threads)
# On Windows (including MinGW), link against Winsock 2
if( WIN32 )
    target_link_libraries( twsapi
        PUBLIC
        ws2_32
    )
endif()

# Intel BID decimal library (__bid64_* used by Decimal.cpp).
# Ships prebuilt at third_party/libbid/<arch>/libbid.(lib|a); override with
# -DTWSAPI_BID_LIBRARY=<path>. See AGENTS.md for how to rebuild it.
find_library(TWSAPI_BID_LIBRARY
    NAMES bid libbid
    PATHS "${PROJECT_SOURCE_DIR}/third_party/libbid/x64"
          "${PROJECT_SOURCE_DIR}/third_party/libbid"
)
if(NOT TWSAPI_BID_LIBRARY)
    message(FATAL_ERROR
        "Intel BID library (libbid) not found. Build it (see Intel_lib_build.txt / AGENTS.md) "
        "and pass -DTWSAPI_BID_LIBRARY=<path to libbid.lib|libbid.a>")
endif()
message(STATUS "twsapi: using BID library ${TWSAPI_BID_LIBRARY}")
target_link_libraries(twsapi PRIVATE "${TWSAPI_BID_LIBRARY}")

target_include_directories(twsapi PUBLIC
    "$<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}>"
    "$<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}/protobuf>"
    "$<INSTALL_INTERFACE:include/twsapi>"
)

if( MSVC )
    target_compile_options( twsapi PRIVATE /W3 )
else()
    target_compile_options( twsapi PRIVATE -Wall -Wextra -pedantic -Wno-unused-parameter )
endif()

# Windows DLL exports/imports via platformspecific.h (TWSAPIDLLEXP).
# Static builds define neither macro.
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
