# AGENTS.md — TWS API 1050.02 (C++ client)

IBKR vendor drop (API 1050.02 in `API_VersionNum.txt`), **no git repo**. Ignore
installer/JRE artifacts (`jre/`, `.install4j/`, `uninstall.exe`).

User goal (NL): *bouw de library (C++) om in een eigen applicatie te kunnen
gebruiken; ik wil zowel dynamisch als statisch kunnen linken.* The CMake target
`twsapi` is the deliverable; both variants are built in separate trees and each
verified with a minimal external consumer (see Verification).

## Map — only this matters

- `source/cppclient/client/` — the library. 25 root `.cpp/.h` (`EClient`,
  `EClientSocket`, `EReader`, `EDecoder`, `EWrapper`, `Decimal`, …) plus
  `protobuf/` with 200 generated `*.pb.cc/.h` pairs. Entry point for own apps:
  subclass `EWrapper` (or `DefaultEWrapper`), use `EClientSocket` +
  `EReader` + `EReaderOSSignal`, then `eConnect(host, port, clientId)`.
  Copy that wiring from `samples/Cpp/TestCppClient/TestCppClient.cpp`.
- `source/proto/*.proto` — source of the generated protobuf code.
- `CMakeLists.txt` + `twsapiConfig.cmake.in` (root), `vcpkg.json` (manifest
  pinning Protobuf 5.29.5 via builtin-baseline `c3ce06e5…`), and
  `source/cppclient/client/CMakeLists.txt` — the build (fixed, see below).
- `third_party/libbid/x64/libbid.lib` — prebuilt Intel BID library (`/MD`),
  license in `third_party/libbid/INTEL_BID_LICENSE.txt`.
- `samples/Cpp/TestCppClient/` — sample app, **not** a test suite (see below).
- `TwsSocketClient.vcxproj` / `TwsSocketClientStatic.vcxproj` — VS reference
  only (hardcoded paths, missing `libbid.lib`); prefer CMake.

## CMake fixes applied (stock build was broken)

1. `cmake_minimum_required` 3.0 → 3.16 (CMake ≥ 4 rejects < 3.5);
   `CMAKE_CXX_STANDARD` 11 → 17 (Protobuf 5.29.5 gencode needs it);
   `_GLIBCXX_DEBUG` Debug flag guarded to non-MSVC.
2. Missing `twsapiConfig.cmake.in` / version file supplied; root now uses
   `configure_package_config_file` + `write_basic_package_version_file`
   (version 1050.02), `INSTALL_CMAKE_DIR` defaults to `lib/cmake/twsapi`,
   and the `export(PACKAGE …)` user-registry call was removed.
3. Client hardcodes no longer: `add_library(twsapi ${SOURCES} ${PB_SOURCES})`
   follows `BUILD_SHARED_LIBS`; `protobuf/*.cc` are compiled (the old
   non-recursive glob missed all 200) and `client/` + `client/protobuf/`
   are PUBLIC include dirs; `Protobuf` + `Threads` are `find_package`d and
   linked PUBLIC (`protobuf::libprotobuf`, `Threads::Threads`, `ws2_32`).
4. Intel BID: `Decimal.cpp` needs `__bid64_*`. `find_library` searches
   `third_party/libbid/x64` first, override `-DTWSAPI_BID_LIBRARY=…`.
   Rebuild: clone `xmake-mirror/IntelRDFPMathLib`, in `LIBRARY/makefile.mak`
   add `/MD` to `CFLAGS` (cl branch) **and** to `CFLAG_F128_CONF` /
   `CFLAG_F53_CONF` (else the .lib mixes LIBCMT/MSVCRT directives), then
   `vcvars64` + `nmake -f makefile.mak CC=cl CALL_BY_REF=0 GLOBAL_RND=0 GLOBAL_FLAGS=0 UNCHANGED_BINARY_FLAGS=0`.
5. Windows exports: CMake defines `TWSAPI_BUILDING_DLL` PRIVATE and
   `TWSAPI_USING_DLL` INTERFACE only for SHARED; `platformspecific.h` maps
   them (plus legacy `TWSAPIDLL`) to `dllexport`/`dllimport`. Static defines
   neither. `TwsSocketClient.def` has empty `EXPORTS` — not a shortcut.
6. Install: `ARCHIVE`+`LIBRARY`→`lib`, `RUNTIME`→`bin`, all headers
   (incl. `*.pb.h`) flattened to `include/twsapi`, `INCLUDES DESTINATION`
   set. `POSITION_INDEPENDENT_CODE ON`. Note MSVC naming: import/static lib
   is `lib/twsapi.lib` (Release; `twsapid.lib` Debug), DLL is
   `bin/libtwsapi.dll` — consumers must link the CMake target, never a filename.

Gotchas:

- CRT policy is **/MD everywhere** (BID rebuilt /MD, triplets below). A `/MT`
  lib in a `/MD` app = LNK2038/duplicate CRT. Keep lib + consumer + protobuf
  triplet on the same runtime.
- `file(GLOB …)` without `CONFIGURE_DEPENDS`: re-run configure after adding
  sources. No `.clang-format` in repo, no `clang-format` on PATH — don't run
  the root `format` target blindly. Lint option stays OFF by default.
- `Makefile.linux` is stale (missing `protobufUnix/` + `libbid.so`).
- Vendor files are GPL-3 — preserve headers, keep diffs minimal/CMake-side.
- Decimal quirk: `stringToDecimal("2147483647")` clears the string and parses
  `""` → bits `0x7c00000000000000`, display `''` (not `UNSET_DECIMAL`). IB semantics, verified.
- `twsapiConfig.cmake.in` must use `find_dependency(Protobuf CONFIG)` and preset
  `Protobuf_PROTOC_EXECUTABLE` from `<prefix>/tools/protobuf` (emulating vcpkg's
  wrapper). Plain `find_dependency(Protobuf)` picks the FindProtobuf module,
  which drops static absl interface deps (126 unresolved externals in a static
  consumer); without the preset, protobuf's module-compat check fails.

## This machine (verified)

- No `cmake`/`cl`/`ninja`/`protoc` on PATH, no git repo. VS 18 (2026)
  Community at `C:\Program Files\Microsoft Visual Studio\18\Community`;
  bundled CMake 4.3.1 at
  `…\Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe`
  (generator `Visual Studio 18 2026`, `-A x64`). Quote paths (spaces!).
- vcpkg at `C:\vcpkg`; `git config --global --add safe.directory C:/vcpkg`
  already set for the agent user (dubious-ownership otherwise). Manifest
  mode (root `vcpkg.json`) installs Protobuf 5.29.5 + abseil **per build
  tree** into `<build>/vcpkg_installed/<triplet>` during configure (~11 min
  first time; cached in vcpkg binary cache afterwards).

## Build flow (verified SHARED + STATIC 2026-12-14)

```powershell
$cmake = 'C:\Program Files\Microsoft Visual Studio\18\Community\Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe'
$tc = 'C:\vcpkg\scripts\buildsystems\vcpkg.cmake'

# shared: protobuf DLLs; static: protobuf static libs, dynamic CRT
& $cmake -S . -B build-shared -G 'Visual Studio 18 2026' -A x64 -DBUILD_SHARED_LIBS=ON `
  -DCMAKE_TOOLCHAIN_FILE=$tc -DVCPKG_TARGET_TRIPLET=x64-windows `
  -DCMAKE_INSTALL_PREFIX="$PWD\install-shared"
& $cmake --build build-shared --config Release --parallel
& $cmake --install build-shared --config Release

& $cmake -S . -B build-static -G 'Visual Studio 18 2026' -A x64 -DBUILD_SHARED_LIBS=OFF `
  -DCMAKE_TOOLCHAIN_FILE=$tc -DVCPKG_TARGET_TRIPLET=x64-windows-static-md `
  -DCMAKE_INSTALL_PREFIX="$PWD\install-static"
& $cmake --build build-static --config Release --parallel
& $cmake --install build-static --config Release
```

`cmake --install` alone is **not** self-contained: the exported target needs
Protobuf. Copy the vcpkg payload into the same prefix (note: `Copy-Item` on
`share\*` fails — use `robocopy`):

```powershell
$src = 'build-shared\vcpkg_installed\x64-windows'   # static: build-static\...\x64-windows-static-md
$dst = 'install-shared'                              # static: install-static
Copy-Item "$src\bin\*.dll" "$dst\bin" -Force        # static triplet has no dlls; skip if empty
Copy-Item "$src\lib\*.lib" "$dst\lib" -Force
Copy-Item "$src\include\*" "$dst\include" -Recurse -Force
robocopy "$src\share" "$dst\share" /E | Out-Null    # exit 1/3 = ok
robocopy "$src\debug" "$dst\debug" /E | Out-Null    # absl/protobuf targets reference debug variants too
robocopy "$src\tools" "$dst\tools" /E | Out-Null    # protoc.exe; protobuf config requires it
```

Optional sample: `-DIBKR_BUILD_TESTCPPCLIENT=ON` (root option, default OFF).

## Consuming from your own app

```cmake
find_package(twsapi REQUIRED)              # plain target `twsapi`, no namespace
target_link_libraries(myapp PRIVATE twsapi)
```
Configure consumer with `-DCMAKE_PREFIX_PATH=<…\install-shared|…\install-static>`
(same config + /MD CRT as the library). Headers are flat:
`#include "EClientSocket.h"`, `#include "Decimal.h"`. For SHARED, put
`install-shared\bin` on `PATH` or next to the exe at runtime
(`libtwsapi.dll` + `libprotobuf.dll` + `abseil_dll.dll`).

## Verification — no unit tests / no ctest

- SHARED verified end-to-end: `dumpbin /exports bin\libtwsapi.dll` lists
  `EClientSocket`/`DecimalFunctions`/…; minimal consumer (construct
  `EClientSocket`+`DefaultEWrapper`+`EReaderOSSignal`, Decimal BID
  add/roundtrip/double conversions) configure+build+run = ALL PASS;
  consumer exe dependents = `libtwsapi.dll` only (plus CRT).
- STATIC verified end-to-end: same consumer source ALL PASS; exe
  `dumpbin /dependents` imports **no** `libtwsapi.dll`/`libprotobuf.dll`/
  `abseil_dll.dll` (system + CRT DLLs only, ~3.7 MB exe). Both consumers were
  re-verified clean after the `Protobuf CONFIG` config-template fix.
- `TestCppClient` needs running TWS/IB Gateway with API sockets enabled
  (default `127.0.0.1:7496`, submits demo orders — paper only). Never an
  automation gate. Regenerating protobuf only with protoc 5.29.5:
  from `source\`: `protoc --proto_path=./proto --cpp_out=./cppclient/client/protobuf proto/*.proto`
