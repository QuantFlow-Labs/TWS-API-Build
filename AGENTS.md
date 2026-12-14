# AGENTS.md — TWS-API-Build (TWS API 1050.02, MSVC/MinGW/Linux)

Superproject that builds IBKR's TWS API C++ client (`twsapi`) and the Intel
BID library (`bid`) from vendored sources, for MSVC, MinGW-w64 and Linux,
each shared + static. User goal (NL): *libbid en TWS API libraries in MSVC,
MinGW en Linux kunnen gebruiken; eenvoudig een nieuwere TWS/libbid-broncode
kunnen bouwen/droppen.*

Git snapshot before the restructure: `362e1c5` (working MSVC-only state).
Build outputs are gitignored (`build/`, `dist/`).

## Layout (read this first)

- `CMakeLists.txt` (root) — superproject: picks `TWSAPI_VERSION` (default
  `1050.02`), locates `vendor/tws-api/<version>/`, builds `bid`, then
  `add_subdirectory(vendor)`. Package version is parsed from the drop's
  `API_VersionNum.txt`, not hardcoded.
- `vendor/tws-api/<version>/` — IBKR drop (pristine except our overlay):
  `source/cppclient/client/` (library + `protobuf/` gencode),
  `source/proto/`, `samples/Cpp/TestCppClient/`, plus overlay
  `CMakeLists.txt` files. Future versions go in sibling dirs; see
  `patches/<version>/` and `scripts/new-tws-version.ps1`.
- `third_party/IntelRDFPMathLib/LIBRARY/` — vendored Intel BID sources
  (`src/` = 226 core files listed in `cmake/bid-sources.cmake`, derived from
  Intel's `makefile.mak` BID_OBJS; `float128/` kept for reference but not
  compiled). `cmake/build-bid.cmake` builds target `bid` (alias
  `IntelDFP::bid`), installed as its own `find_package(bid)` package.
  Prebuilt fallback remains in `third_party/libbid/x64/libbid.lib`.
- `cmake/toolchains/mingw64.cmake` (GNU MinGW UCRT64 first, LLVM-MinGW only
  as last fallback — clang+ld.lld cannot link protobuf:
  `__start_pb_defaults` undefined; prepends MinGW bin to PATH *before*
  chaining vcpkg — vcpkg's compiler detection only inherits PATH),
  `cmake/toolchains/vcpkg-chain.cmake` (finds vcpkg toolchain via
  `-DTWSAPI_VCPKG_CHAIN`, `$VCPKG_ROOT`, `.\vcpkg`, `C:/vcpkg`).
- `CMakePresets.json` (schema 6, CMake ≥ 3.25; the chain-toolchain file
  avoids `$env{}` macros in presets entirely;
  `installPresets` does not exist in CMake, install with
  `cmake --install build/<preset>`): `msvc-shared/static`,
  `mingw-shared/static`, `linux-shared/static` (host-conditioned).
  Generators: VS2026 for MSVC, MinGW Makefiles (no ninja on this machine),
  Unix Makefiles for Linux.
- `scripts/build-matrix.ps1` (Windows) / `.sh` (Linux): configure→build→
  install→copy vcpkg payload→verify `examples/consumer-test` + `bid-test`.
- `dist/<toolchain>/x64/<shared|static>/<version>/` — install prefixes
  (replaces old root `install-shared/`, deleted after migration).

## Library build facts

- `twsapi` type follows `BUILD_SHARED_LIBS`; C++17 (Protobuf 5.29.5);
  public headers include `*.pb.h` flatly, hence `client/` + protobuf dir
  (vendored or generated) are PUBLIC includes and all headers install
  flattened to `include/twsapi`.
- Protobuf: `TWSAPI_GEN_PROTOBUF` regenerates gencode from
  `vendor/.../source/proto/*.proto` into `${BINARY_DIR}/proto-gen`
  (default ON on Linux, OFF elsewhere). vcpkg manifest (`vcpkg.json`)
  pins the baseline where protobuf == 5.29.5 (`c3ce06e5…`); triplets:
  MSVC `x64-windows`/`x64-windows-static-md`, MinGW
  `x64-mingw-dynamic`/`x64-mingw-static`, Linux `x64-linux`/`x64-linux-release`.
- BID: defines `DECIMAL_CALL_BY_REFERENCE=0`, `DECIMAL_GLOBAL_ROUNDING=0`,
  `DECIMAL_GLOBAL_EXCEPTION_FLAGS=0`, `USE_COMPILER_F128/F80_TYPE=0`,
  `WINDOWS` or `LINUX`. MSVC inherits `/MD`; warnings silenced (`/W0`, `-w`).
  On non-MSVC, `bid_fegetexceptflag.c`/`bid_fesetexceptflag.c` are excluded
  (their `<fenv.h>` include conflicts with BID's `fexcept_t` typedef on
  UCRT/glibc; nothing else references them). MinGW must be GNU (UCRT64):
  LLVM-MinGW's ld.lld cannot link protobuf (`__start_pb_defaults`).
  `twsapi` links `bid` PRIVATE; the exported static config therefore needs
  `find_dependency(bid)` (in `cmake/twsapiConfig.cmake.in`, conditional on
  `TARGET bid` at configure time — see vendor overlay CMakeLists).
- `twsapiConfig.cmake.in` also presets `Protobuf_PROTOC_EXECUTABLE` from
  `<prefix>/tools/protobuf` and uses `find_dependency(Protobuf CONFIG)`
  (module mode drops static absl deps; without preset, protobuf's
  module-compat check fails). Payload copy must include `share/`, `debug/`
  *and* `tools/` (scripts do this via robocopy/cp).
- Windows exports: `TWSAPI_BUILDING_DLL` PRIVATE + `TWSAPI_USING_DLL`
  INTERFACE only for `WIN32 AND BUILD_SHARED_LIBS`; MinGW/gcc uses the same
  `__declspec` path in `platformspecific.h`. Linux exports everything.
- CRT: MSVC = `/MD` everywhere (static triplet is `static-md`). MinGW/Linux
  have no CRT-mismatch concept but static presets still link protobuf
  statically (check consumer with `objdump -p` for MinGW runtime DLLs).

## This machine / environments

- Windows host: VS 18 (2026) Community, bundled CMake 4.3.1 at
  `C:\Program Files\Microsoft Visual Studio\18\Community\Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe`
  (not on PATH). GNU MinGW gcc 16.2 installed via MSYS2 UCRT64
  (`C:\msys64\ucrt64\bin\gcc.exe`, packages mingw-w64-ucrt-x86_64-gcc/-make/-ninja;
  the mingw64 env has a gcc-libs conflict — do not -Syu lightly).
  LLVM-MinGW at `C:\Qt\Tools\llvm-mingw1706_64\bin` is present but
  incompatible with protobuf (ld.lld __start_pb_defaults) — do not use it.
  vcpkg downloads its own ninja for port builds. vcpkg at `C:\vcpkg`
  (`git config --global --add safe.directory C:/vcpkg` already set).
- Linux: user builds on a **different Linux machine** — deliverable there is
  presets + `scripts/build-matrix.sh` + README §6/7; cannot be verified here.
  Linux presets need CMake ≥ 3.25 (preset schema 6).
- Physical layout: on the HOST, `D:\Users\andre\Projects\TWS API 1050.02`
  is a real directory (user verified: the `C:\TWS API 1050.02` /
  `D:\TWS API 1050.02` root folders do NOT exist there — they only appear
  as synthetic junction targets inside this agent sandbox, where the
  workspace is presented via `C:\Users\Opencode\Projects\...`). Desired end
  state: that directory renamed to `D:\Users\andre\Projects\TWS-API-Build`.
  `scripts/rename-project.ps1` does a same-parent (sibling) rename of the
  script's own project folder and aborts in the sandbox (detects both
  `OPENCODE_SESSION_ID` and `\Users\Opencode\` paths — the integrated
  terminal may lack the env var). NEVER cross-drive `Move-Item` a project
  folder: it copies then deletes and fails halfway on locked `.git` files
  (happened 2026-12-14; recovered by restoring `.git` from the partial copy
  and root files from git — source was intact, partial dest deleted).
  Run it on the host from the parent folder with VS/OpenCode closed
  (Explorer rename is equivalent), then reopen from the new path and
  rebuild one variant.

## Verification status

- MSVC shared + static: PASS end-to-end via `build-matrix.ps1 -Toolchains msvc`
  (consumer ALL PASS, bid-test PASS, static exe imports no twsapi/protobuf DLLs).
- MinGW (GNU UCRT64 gcc 16.2) shared + static: PASS end-to-end via
  `build-matrix.ps1 -Toolchains mingw` (consumer + bid-test ALL PASS; static
  exe imports no twsapi/protobuf DLLs but still libstdc++/libgcc_s_seh/
  libwinpthread). LLVM-MinGW does not work (ld.lld `__start_pb_defaults`).
- Linux: script/presets delivered, to be run on the user's Linux machine.
- No unit tests exist; verification = `examples/consumer-test` (Decimal BID
  checks + EClientSocket construction, no connection) and `examples/bid-test`
  (standalone `__bid64_*` mul/add) built+run per toolchain×linkage.
  `TestCppClient` needs TWS/Gateway + paper account — never an automation gate.
- Decimal quirk (verified): `stringToDecimal("2147483647")` → bits
  `0x7c00000000000000`, display `''` (not UNSET_DECIMAL). IB semantics.

## Dropping a new TWS version / BID release

- TWS: `scripts\new-tws-version.ps1 -Version <x> -DropPath <extracted IBKR drop> [-UpdatePins]`
  copies `source/ samples/ API_VersionNum.txt`, clones overlay CMake files
  from the previous version, applies `patches/<prev>/platformspecific.patch`
  (fallback: copy patched header + review `git diff`), detects protobuf
  gencode version and proposes the vcpkg baseline. Then review diff + run
  the build matrix. Overlay details: `patches/<version>/README.md`.
- BID: replace `third_party/IntelRDFPMathLib/` with a newer Intel download
  and regenerate `cmake/bid-sources.cmake` from its `makefile.mak` BID_OBJS.

Vendor files are GPL-3 (IBKR), Intel BID under its own license
(`third_party/IntelRDFPMathLib/eula.txt`) — preserve headers, keep changes
in overlay/patch files rather than editing vendor sources deeper than needed.
