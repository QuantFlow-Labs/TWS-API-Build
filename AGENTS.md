# AGENTS.md — TWS-API-Build (TWS API 1050.02, MSVC/MinGW/Linux)

Superproject building IBKR's C++ client (`twsapi`) and Intel BID (`bid`) from
vendored sources: 3 toolchains × shared/static, installed under
`dist/<toolchain>/x64/<shared|static>/<version>/`. `README.md` is the
user-facing detail (§6 building, §7 dropping versions); this file records
only traps verified in code/scripts. Trust executable sources over comments
when they conflict — several header comments are stale (e.g. the MinGW
toolchain header and `build-matrix.sh`'s CMake-version note). There is no
CI, test runner, or lint gate in this repo; don't go hunting for one.

## Commands (use these, don't invent them)

- Full Windows matrix (configure→build→install→copy vcpkg payload→run both
  smoke tests, ends `ALL PASS` or exit 1):
  `.\scripts\build-matrix.ps1 [-Toolchains msvc|mingw] [-Linkages shared|static] [-SkipConsumer]`
- Linux (different machine): `./scripts/build-matrix.sh` — requires
  `VCPKG_ROOT` set and CMake ≥ 3.25 (preset schema 6), despite its header
  comment saying 3.21.
- Manual single preset works too, e.g. `cmake --preset msvc-shared`,
  `cmake --build --preset msvc-shared --parallel`,
  `cmake --install build\msvc-shared --config Release` (there is no
  `installPresets` in CMake). **But `cmake --install` alone is not a usable
  prefix**: afterwards copy the payload from
  `build/<preset>/vcpkg_installed/<triplet>/` (`bin/ lib/ include/ share/
  debug/ tools/`) next to the installed files — or just use the matrix
  script, which does this.
- `cmake` is not on PATH on this Windows host; the matrix script prefers
  the VS-bundled one at `C:\Program Files\Microsoft Visual Studio\18\
  Community\Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe`.
- Sources are collected with `file(GLOB …)` (client `*.cpp`, `protobuf/*.cc`,
  regen `*.proto`, BID headers): after adding/removing such files, re-run
  the configure step or the change is silently ignored.
- Never run the vendor overlay's `format` target: it runs
  `clang-format -i` in place over the whole vendor tree, and this repo has
  no `.clang-format`.

## Layout (read this first)

- Root `CMakeLists.txt` — picks `TWSAPI_VERSION` (hardcoded default
  `1050.02`, not auto-detected), locates `vendor/tws-api/<version>/`,
  builds `bid` first, then `add_subdirectory(vendor)`. Package version is
  parsed from the drop's `API_VersionNum.txt`, not hardcoded.
- Do **not** configure `vendor/tws-api/<version>/` standalone: its overlay
  CMakeLists expects the superproject's variables, `cmake/*.cmake.in`
  templates, and the `bid` target to exist first.
- `vendor/tws-api/<version>/` — IBKR drop, pristine except our overlay
  (3 `CMakeLists.txt` files + the `platformspecific.h` patch; everything
  else is untouched IBKR code — see `patches/<version>/README.md`). Keep
  changes in the overlay, not deeper in vendor sources. Future versions go
  in sibling dirs.
- `third_party/IntelRDFPMathLib/LIBRARY/` — vendored Intel BID sources.
  `cmake/bid-sources.cmake` lists the 226 core files from Intel's
  `makefile.mak` BID_OBJS (regen instructions in its header);
  `cmake/build-bid.cmake` builds target `bid` (alias `IntelDFP::bid`),
  installed as its own `find_package(bid)` package. The `float128/` dpml_*
  helpers are intentionally excluded. Prebuilt fallback (MSVC only in
  practice): `third_party/libbid/x64/libbid.lib`, used when
  `TWSAPI_BUILD_BID=OFF` or the BID sources are absent.
- `cmake/toolchains/mingw64.cmake` (GNU MinGW UCRT64 first, LLVM-MinGW only
  as last fallback; prepends the MinGW bin to PATH *before* chaining vcpkg,
  because vcpkg's compiler detection only inherits PATH) and
  `cmake/toolchains/vcpkg-chain.cmake` (finds vcpkg via
  `-DTWSAPI_VCPKG_CHAIN`, `$VCPKG_ROOT`, `.\vcpkg`, `C:/vcpkg`).
- `CMakePresets.json`: `msvc-shared/static`, `mingw-shared/static`,
  `linux-shared/static` (host-conditioned). Presets hardcode the generator
  name `Visual Studio 18 2026`, versioned install prefixes, and (MinGW
  presets) `TWSAPI_VCPKG_CHAIN=C:/vcpkg/…` — on another machine adjust the
  presets or use `CMakeUserPresets.json` (gitignored). Keep the preset
  prefix version, the root default version, and `vcpkg.json` in sync: the
  matrix scripts derive the version from the last-sorted vendor dir.
- `build/` and `dist/` are gitignored build outputs.

## Library build facts

- `twsapi` type follows `BUILD_SHARED_LIBS`; use separate build trees per
  linkage (presets already do). C++17, Protobuf 5.29.5. Public headers
  include `*.pb.h` flatly, hence `client/` + the protobuf dir (vendored or
  generated) are PUBLIC includes and headers install flattened to
  `include/twsapi`.
- Protobuf: `TWSAPI_GEN_PROTOBUF` regenerates gencode from
  `vendor/…/source/proto/*.proto` into `${BINARY_DIR}/proto-gen` (default
  ON on Linux, OFF elsewhere, where the vendored gencode in
  `client/protobuf/` is used). `vcpkg.json` pins the baseline where
  protobuf == 5.29.5 (`c3ce06e5…`); triplets: MSVC
  `x64-windows`/`x64-windows-static-md`, MinGW
  `x64-mingw-dynamic`/`x64-mingw-static`, Linux
  `x64-linux`/`x64-linux-release`.
- BID: defines `DECIMAL_CALL_BY_REFERENCE=0`, `DECIMAL_GLOBAL_ROUNDING=0`,
  `DECIMAL_GLOBAL_EXCEPTION_FLAGS=0`, `USE_COMPILER_F128/F80_TYPE=0`,
  `WINDOWS` or `LINUX`. MSVC inherits `/MD`; warnings silenced (`/W0`, `-w`).
  On non-MSVC, `bid_fegetexceptflag.c`/`bid_fesetexceptflag.c` are excluded
  (their `<fenv.h>` include conflicts with BID's `fexcept_t` typedef on
  UCRT/glibc; nothing else references them). `twsapi` links `bid` PRIVATE;
  the exported static config therefore needs `find_dependency(bid)` (in
  `cmake/twsapiConfig.cmake.in`, conditional on `TARGET bid` at configure
  time — see the vendor overlay CMakeLists).
- `twsapiConfig.cmake.in` also presets `Protobuf_PROTOC_EXECUTABLE` from
  `<prefix>/tools/protobuf` and uses `find_dependency(Protobuf CONFIG)`
  (module mode drops static absl deps; without the preset, protobuf's
  module-compat check fails). A usable prefix always needs the full tree
  (`share/`, `debug/`, `tools/`) — never copy loose files out of a prefix.
- Windows exports: `TWSAPI_BUILDING_DLL` PRIVATE + `TWSAPI_USING_DLL`
  INTERFACE only for `WIN32 AND BUILD_SHARED_LIBS`; MinGW/gcc uses the same
  `__declspec` path in `platformspecific.h`. Linux exports everything.
- CRT: MSVC = `/MD` everywhere (static triplet is `static-md`). MinGW/Linux
  have no CRT-mismatch concept but static presets still link protobuf
  statically (check a consumer with `objdump -p` for MinGW runtime DLLs).
- The vendor overlay defaults `CMAKE_BUILD_TYPE` to Debug when unset
  (non-MSVC then also gets `_GLIBCXX_DEBUG` and the `d` postfix). Presets
  force Release; pass `CMAKE_BUILD_TYPE` explicitly for manual
  single-config builds or you'll get a surprising Debug build.

## This machine / environments

- Windows host: VS 18 (2026) Community with bundled CMake 4.3.1 (path
  above, not on PATH). GNU MinGW gcc 16.2 via MSYS2 UCRT64
  (`C:\msys64\ucrt64\bin\gcc.exe`, packages
  `mingw-w64-ucrt-x86_64-gcc/-make/-ninja`; do not `-Syu` the `mingw64`
  env lightly — it has a gcc-libs conflict). vcpkg at `C:\vcpkg`
  (`safe.directory` already set; vcpkg downloads its own ninja).
- LLVM-MinGW at `C:\Qt\Tools\llvm-mingw1706_64\bin` is present but
  **incompatible** with protobuf: clang+`ld.lld` cannot synthesize the
  `__start_pb_defaults` section symbols. Both the toolchain file and
  `build-matrix.ps1` silently fall back to it when UCRT64 is missing — if
  you hit `__start_pb_defaults`, check which compiler actually ran before
  debugging protobuf.
- Linux builds run on a **different machine** (user's); here we can only
  deliver presets + `scripts/build-matrix.sh` + README §6/7, unverified.
- Sandbox paths (`C:\Users\Opencode\Projects\…`) are not the host layout
  (`D:\Users\andre\Projects\TWS-API-Build`). NEVER cross-drive `Move-Item`
  a project folder: it copies then deletes and fails halfway on locked
  `.git` files (happened 2026-12-14). `scripts/rename-project.ps1` is a
  host-only, same-parent sibling rename and aborts inside the OpenCode
  sandbox; README §7 has the procedure. After any move/rename, delete
  `CMakeCache.txt`+`CMakeFiles/` in each `build/<preset>/` (keep
  `vcpkg_installed/`) or the configure fails with a cache path mismatch.

## Verification

- No unit tests; verification = `examples/consumer-test` (Decimal/BID
  checks + `EClientSocket` construction, no connection) and
  `examples/bid-test` (standalone `__bid64_*` mul/add), built and run per
  toolchain×linkage by the matrix scripts. `TestCppClient` needs
  TWS/Gateway + a paper account (it sends demo orders) — never an
  automation gate.
- Recorded status — rerun for your change, don't trust it as current:
  MSVC shared+static and MinGW (GNU UCRT64) shared+static PASS end-to-end,
  last full rebuild 2026-12-14 (static exes import no twsapi/protobuf
  DLLs; MinGW static still needs
  `libstdc++`/`libgcc_s_seh`/`libwinpthread`). Linux not yet run.
- Decimal quirk (verified): `stringToDecimal("2147483647")` → bits
  `0x7c00000000000000`, display `''` (not UNSET_DECIMAL). IB semantics —
  don't "fix" it.

## Dropping a new TWS version / BID release

- TWS: `scripts\new-tws-version.ps1 -Version <x> -DropPath <extracted IBKR drop> [-UpdatePins]`
  copies `source/ samples/ API_VersionNum.txt` (+ license files if
  present), clones overlay CMake files from the previous version, applies
  `patches/<prev>/platformspecific.patch` (fallback: copy patched header +
  review it — only the patch may differ), detects the protobuf gencode
  version and proposes the vcpkg baseline; `-UpdatePins` also updates the
  `vcpkg.json` baseline, `CMakePresets.json` prefixes and the root default
  version. `vcpkg.json` `version-string` is NOT updated by the script —
  set it by hand. There is no `.ps1` on Linux: do the same steps manually
  (README §7 has the exact commands). Then review and run the build
  matrix; delete old `build/` trees if the baseline changed
  (`vcpkg_installed` is per-tree).
- BID: replace `third_party/IntelRDFPMathLib/` with a newer Intel download
  and regenerate `cmake/bid-sources.cmake` from its `makefile.mak` BID_OBJS.

Vendor files are GPL-3 (IBKR), Intel BID under its own license
(`third_party/IntelRDFPMathLib/eula.txt`) — preserve headers.
