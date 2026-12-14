# C++ TestCppClient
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
add_executable(TestCppClient ${SOURCES})
set_target_properties(TestCppClient
        PROPERTIES
        RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/bin"
)
target_link_libraries(TestCppClient PRIVATE twsapi)
target_link_libraries(TestCppClient PUBLIC Threads::Threads)
# TWSAPI_VENDOR_DIR is set by the superproject/overlay (vendor drop root).
target_include_directories(TestCppClient PRIVATE "${TWSAPI_VENDOR_DIR}/source/cppclient/" "${TWSAPI_VENDOR_DIR}/source/cppclient/client/" "${TWSAPI_VENDOR_DIR}/source/cppclient/client/protobuf/")

if( MSVC )
    target_compile_options( TestCppClient PRIVATE /W3 )
else()
    target_compile_options( TestCppClient PRIVATE -Wall -Wextra -pedantic -Wno-unused-parameter )
endif()

install(TARGETS TestCppClient DESTINATION bin)

FILE(GLOB HEADERS "*.h")
install(FILES ${HEADERS} DESTINATION "include/tws-api")