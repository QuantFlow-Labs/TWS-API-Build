# Builds the Intel Decimal Floating-Point Math Library (libbid) from the
# vendored sources in third_party/IntelRDFPMathLib/ as an installable CMake
# package (find_package(bid), target `bid`, alias IntelDFP::bid).
#
# Configuration matches IBKR's documented build (Intel_lib_build.txt) and the
# makefile defaults for the "000" variant:
#   CALL_BY_REF=0  GLOBAL_RND=0  GLOBAL_FLAGS=0  UNCHANGED_BINARY_FLAGS=0
#
# Scope: the BID_OBJS core list from Intel's makefile.mak (bid32/64/128
# arithmetic, conversions, string <-> decimal; see cmake/bid-sources.cmake).
# The FLOAT128/FLOAT53 dpml_* helpers (float128 transcendentals compiled
# multiple times with different defines) are intentionally excluded; the
# archive members that reference them only fail to link if actually pulled.
#
# If third_party/IntelRDFPMathLib is absent, TWSAPI_HAVE_BID_SOURCE is OFF
# and the twsapi overlay falls back to a prebuilt libbid (find_library).

set(BID_DROP_DIR "${CMAKE_SOURCE_DIR}/third_party/IntelRDFPMathLib"
    CACHE PATH "Intel RDFP Math Library drop directory (contains LIBRARY/)")
set(BID_SRC_DIR "${BID_DROP_DIR}/LIBRARY/src")
set(TWSAPI_HAVE_BID_SOURCE OFF)

if(EXISTS "${BID_SRC_DIR}/bid64_add.c")
    set(TWSAPI_HAVE_BID_SOURCE ON)
    include("${CMAKE_SOURCE_DIR}/cmake/bid-sources.cmake")
    if(NOT MSVC)
        # bid_fegetexceptflag.c / bid_fesetexceptflag.c #include <fenv.h>
        # before bid_functions.h, whose fexcept_t typedef then conflicts
        # with the system one (UCRT: unsigned long, glibc: struct).
        # Nothing else in BID references these two entry points (verified),
        # and MSVC builds keep them (that path skips <fenv.h> by design).
        list(REMOVE_ITEM BID_CORE_SOURCES
            "${BID_SRC_DIR}/bid_fegetexceptflag.c"
            "${BID_SRC_DIR}/bid_fesetexceptflag.c")
    endif()

    file(GLOB BID_HEADERS "${BID_SRC_DIR}/*.h")

    add_library(bid STATIC ${BID_CORE_SOURCES} ${BID_HEADERS})
    add_library(IntelDFP::bid ALIAS bid)

    target_include_directories(bid PUBLIC
        "$<BUILD_INTERFACE:${BID_SRC_DIR}>"
        "$<INSTALL_INTERFACE:include/bid>"
    )
    target_compile_definitions(bid PRIVATE
        DECIMAL_CALL_BY_REFERENCE=0
        DECIMAL_GLOBAL_ROUNDING=0
        DECIMAL_GLOBAL_EXCEPTION_FLAGS=0
        USE_COMPILER_F128_TYPE=0
        USE_COMPILER_F80_TYPE=0
    )
    if(WIN32)
        target_compile_definitions(bid PRIVATE WINDOWS)
    else()
        target_compile_definitions(bid PRIVATE LINUX)
    endif()
    if(MSVC)
        target_compile_options(bid PRIVATE /W0)
    elseif(CMAKE_C_COMPILER_ID MATCHES "GNU|Clang")
        target_compile_options(bid PRIVATE -w)
    endif()

    set_target_properties(bid PROPERTIES
        OUTPUT_NAME bid
        PREFIX "lib"
        DEBUG_POSTFIX "d"
        POSITION_INDEPENDENT_CODE ON
    )

    install(TARGETS bid EXPORT bid-targets
        ARCHIVE DESTINATION lib
        LIBRARY DESTINATION lib
        RUNTIME DESTINATION bin
        INCLUDES DESTINATION include/bid)
    install(FILES ${BID_HEADERS} DESTINATION include/bid)

    include(CMakePackageConfigHelpers)
    configure_package_config_file(
        "${CMAKE_SOURCE_DIR}/cmake/bidConfig.cmake.in"
        "${CMAKE_BINARY_DIR}/bidConfig.cmake"
        INSTALL_DESTINATION "lib/cmake/bid")
    write_basic_package_version_file(
        "${CMAKE_BINARY_DIR}/bidConfigVersion.cmake"
        VERSION 2.0
        COMPATIBILITY SameMajorVersion)
    install(FILES
        "${CMAKE_BINARY_DIR}/bidConfig.cmake"
        "${CMAKE_BINARY_DIR}/bidConfigVersion.cmake"
        DESTINATION "lib/cmake/bid")
    install(EXPORT bid-targets DESTINATION "lib/cmake/bid")
else()
    message(WARNING
        "Intel BID sources not found in ${BID_DROP_DIR} - twsapi will fall back "
        "to a prebuilt libbid (third_party/libbid).")
endif()
