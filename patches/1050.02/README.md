# Overlay for TWS API 1050.02

The IBKR drop in `vendor/tws-api/1050.02/` is **not pristine**: our build glue
lives inside it so the superproject can build it like before. For a new
version, `scripts/new-tws-version.ps1` copies these overlay files into the new
vendor directory and applies the patch below. Everything else in the vendor
tree is untouched IBKR code.

Overlay files (copied from the previous version by the script):

- `vendor/tws-api/<version>/CMakeLists.txt` — install dirs, package-config
  generation (version from `API_VersionNum.txt`), TestCppClient option.
- `vendor/tws-api/<version>/source/cppclient/client/CMakeLists.txt` —
  `BUILD_SHARED_LIBS`-based `twsapi` target, protobuf sources (vendored or
  regenerated), `bid` target link, DLL export/import defines.
- `vendor/tws-api/<version>/samples/Cpp/TestCppClient/CMakeLists.txt`
  — include paths via `TWSAPI_VENDOR_DIR`.

Patch:

- `platformspecific.patch` — adds `TWSAPI_BUILDING_DLL` (dllexport) and
  `TWSAPI_USING_DLL` (dllimport) handling next to IBKR’s legacy `TWSAPIDLL`
  macro. Apply with `git apply` from the vendor version directory.
  Verified with `git apply --check` against the pristine 1050.02 header.
