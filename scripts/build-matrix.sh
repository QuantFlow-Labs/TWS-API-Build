#!/usr/bin/env bash
# Linux build matrix: builds shared + static variants via CMake presets,
# installs into dist/linux/x64/<linkage>/<version>/, copies the vcpkg payload
# alongside and verifies examples/consumer-test + examples/bid-test.
# Prerequisites: cmake >= 3.21, a C++17 compiler, vcpkg with VCPKG_ROOT set
# (the linux presets read ${VCPKG_ROOT}/scripts/buildsystems/vcpkg.cmake).
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="$(ls vendor/tws-api | sort | tail -1)"
echo "TWS API version: $VERSION"
[ -n "${VCPKG_ROOT:-}" ] || { echo "ERROR: VCPKG_ROOT is not set" >&2; exit 1; }

declare -A TRIPLETS=( [shared]=x64-linux [static]=x64-linux-release )
FAILED=0

for LINK in shared static; do
    PRESET="linux-$LINK"
    TRIPLET="${TRIPLETS[$LINK]}"
    DST="$PWD/dist/linux/x64/$LINK/$VERSION"
    echo "=== $PRESET ==="
    cmake --preset "$PRESET"
    cmake --build --preset "$PRESET" --parallel
    cmake --install "build/$PRESET"

    SRC="build/$PRESET/vcpkg_installed/$TRIPLET"
    echo "Copying vcpkg payload ($TRIPLET) -> $DST"
    mkdir -p "$DST/lib" "$DST/bin"
    cp -a "$SRC/lib/." "$DST/lib/" 2>/dev/null || true
    cp -a "$SRC/bin/." "$DST/bin/" 2>/dev/null || true
    cp -a "$SRC/include/." "$DST/include/"
    for d in share debug tools; do
        [ -d "$SRC/$d" ] && cp -a "$SRC/$d" "$DST/$d"
    done

    for EXAMPLE in consumer-test bid-test; do
        BDIR="$PWD/build/verify-$PRESET-$EXAMPLE"
        cmake -S "examples/$EXAMPLE" -B "$BDIR" \
            -DCMAKE_BUILD_TYPE=Release -DCMAKE_PREFIX_PATH="$DST"
        cmake --build "$BDIR" --parallel
        if [ "$LINK" = shared ]; then
            LD_LIBRARY_PATH="$DST/lib:$DST/bin:${LD_LIBRARY_PATH:-}" "$BDIR/$EXAMPLE"
        else
            "$BDIR/$EXAMPLE"
        fi || FAILED=1
    done
done

if [ "$FAILED" -ne 0 ]; then echo "FAILURES PRESENT"; exit 1; fi
echo "ALL PASS"
