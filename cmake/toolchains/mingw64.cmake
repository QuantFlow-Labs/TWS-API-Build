# MinGW-w64 toolchain (LLVM-MinGW on this machine).
#
# Compiler lookup order:
#   1. $ENV{MINGW_PREFIX}/bin
#   2. C:/Qt/Tools/llvm-mingw1706_64/bin (present on this machine)
#   3. PATH
#
# Optionally chain the vcpkg toolchain: pass
#   -DTWSAPI_VCPKG_CHAIN=C:/vcpkg/scripts/buildsystems/vcpkg.cmake
# (the presets do this). Compilers are forced after the vcpkg include so a
# vcpkg MSVC-oriented toolchain cannot silently switch us to cl.exe.

set(CMAKE_SYSTEM_NAME Windows)
set(CMAKE_SYSTEM_PROCESSOR AMD64)

# Locate the MinGW bin directory, searching well-known locations first.
set(_mingw_search_paths "")
if(DEFINED ENV{MINGW_PREFIX} AND NOT "$ENV{MINGW_PREFIX}" STREQUAL "")
    list(APPEND _mingw_search_paths "$ENV{MINGW_PREFIX}/bin")
endif()
# GNU MinGW (MSYS2) must come first: LLVM-MinGW's clang+ld.lld cannot link
# protobuf (ld.lld does not synthesize __start_/__stop_ section symbols).
list(APPEND _mingw_search_paths "C:/msys64/ucrt64/bin" "C:/msys64/mingw64/bin")
list(APPEND _mingw_search_paths "C:/Qt/Tools/llvm-mingw1706_64/bin")
find_program(_MINGW_GCC NAMES x86_64-w64-mingw32-gcc gcc
    PATHS ${_mingw_search_paths} NO_DEFAULT_PATH)
if(NOT _MINGW_GCC)
    find_program(_MINGW_GCC NAMES x86_64-w64-mingw32-gcc gcc REQUIRED)
endif()
get_filename_component(_mingw_bin "${_MINGW_GCC}" DIRECTORY)

# vcpkg's compiler detection runs in a subprocess that only inherits PATH,
# so put the MinGW bin first before chaining the vcpkg toolchain below.
set(ENV{PATH} "${_mingw_bin};$ENV{PATH}")

macro(_mingw_set tool var fallback_name)
    find_program(${var} NAMES ${fallback_name}
        PATHS "${_mingw_bin}" NO_DEFAULT_PATH)
    if(${var})
        set(${var} "${${var}}" CACHE FILEPATH "" FORCE)
    endif()
endmacro()

set(CMAKE_C_COMPILER "${_MINGW_GCC}" CACHE FILEPATH "C compiler (MinGW)" FORCE)
_mingw_set(_mingw_bin CMAKE_CXX_COMPILER g++)
if(NOT CMAKE_CXX_COMPILER)
    find_program(CMAKE_CXX_COMPILER NAMES g++ REQUIRED)
    set(CMAKE_CXX_COMPILER "${CMAKE_CXX_COMPILER}" CACHE FILEPATH "" FORCE)
endif()
_mingw_set(_mingw_bin CMAKE_RC_COMPILER windres)
_mingw_set(_mingw_bin CMAKE_AR ar)
_mingw_set(_mingw_bin CMAKE_RANLIB ranlib)
_mingw_set(_mingw_bin CMAKE_STRIP strip)
_mingw_set(_mingw_bin CMAKE_MAKE_PROGRAM mingw32-make)
# Prefer ninja when the Ninja generator is used (faster, parallel by default).
if(CMAKE_GENERATOR MATCHES "^Ninja")
    _mingw_set(_mingw_bin CMAKE_MAKE_PROGRAM ninja)
endif()

set(CMAKE_FIND_ROOT_PATH "${_mingw_bin}/..")
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
set(CMAKE_TRY_COMPILE_TARGET_TYPE STATIC_LIBRARY)

# Optional vcpkg chaining (triplet selected by the preset).
if(DEFINED TWSAPI_VCPKG_CHAIN AND EXISTS "${TWSAPI_VCPKG_CHAIN}")
    include("${TWSAPI_VCPKG_CHAIN}")
    # Re-force MinGW compilers in case the vcpkg toolchain overwrote them.
    set(CMAKE_C_COMPILER "${_MINGW_GCC}" CACHE FILEPATH "" FORCE)
    if(CMAKE_CXX_COMPILER)
        get_filename_component(_cxx_bin "${CMAKE_CXX_COMPILER}" DIRECTORY)
        if(NOT _cxx_bin STREQUAL _mingw_bin)
            find_program(_MINGW_GXX NAMES g++ PATHS "${_mingw_bin}" NO_DEFAULT_PATH)
            set(CMAKE_CXX_COMPILER "${_MINGW_GXX}" CACHE FILEPATH "" FORCE)
        endif()
    endif()
endif()
