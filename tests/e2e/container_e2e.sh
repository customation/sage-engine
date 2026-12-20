#!/bin/sh
# SPDX-License-Identifier: AGPL-3.0-or-later
# Linux build + end-to-end check, for a rust:1-trixie container.
#
# Mounts expected (override with the variables below):
#   $SERVER  this repository                       (default /work/sage-engine)
#   $BGSAGE  a customation/bgsage `gbase` tree     (default /work/bgsage)
# Both may be mounted read-only: everything built lands under /tmp.
#
# Builds libbgsage_capi.so with the engine's own CMake project (the same one
# the release workflow uses), runs its smoke test, builds the daemon, runs
# the unit tests and the stdio end-to-end driver.
set -eu

BGSAGE=${BGSAGE:-/work/bgsage}
SERVER=${SERVER:-/work/sage-engine}
CAPI_BUILD=${CAPI_BUILD:-/tmp/bgsage-capi-build}
export CARGO_TARGET_DIR=${CARGO_TARGET_DIR:-/tmp/sage-engine-target}
MODEL=$BGSAGE/models/sl_s13_cubeful.dcfn

echo "== installing build tools =="
apt-get update -qq >/dev/null
apt-get install -y -qq cmake python3 >/dev/null

echo "== building libbgsage_capi.so =="
cmake -S "$BGSAGE/cpp/capi" -B "$CAPI_BUILD" -DCMAKE_BUILD_TYPE=Release >/dev/null
cmake --build "$CAPI_BUILD" -j "$(nproc)" | tail -2
"$CAPI_BUILD/capi_smoke" "$MODEL"

echo "== building and unit-testing sage-engine =="
cd "$SERVER"
cargo build --release 2>&1 | tail -2
cargo test --release 2>&1 | grep "test result"

echo "== running E2E =="
python3 "$SERVER/tests/e2e/run_e2e.py" \
    "$CARGO_TARGET_DIR/release/sage-engine" \
    "$CAPI_BUILD/libbgsage_capi.so" \
    "$MODEL"
