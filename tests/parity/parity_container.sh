#!/bin/sh
# SPDX-License-Identifier: AGPL-3.0-or-later
# Parity on Linux, for a rust:1-trixie container: the daemon
# (libbgsage_capi, built from the mounted bgsage tree) against the cloud
# worker's mapping (BgSageEngine over the published bgsage wheel of the
# SAME version as that tree). The wheel is what the cloud runs, so agreement
# here is agreement between the desktop engine and the fleet.
#
# Mounts expected, as in tests/e2e/container_e2e.sh, plus:
#   $WORKER  the bgsage-worker repository          (default /work/bgsage-worker)
set -eu

BGSAGE=${BGSAGE:-/work/bgsage}
SERVER=${SERVER:-/work/sage-engine}
WORKER=${WORKER:-/work/bgsage-worker}
CAPI_BUILD=${CAPI_BUILD:-/tmp/bgsage-capi-build}
export CARGO_TARGET_DIR=${CARGO_TARGET_DIR:-/tmp/sage-engine-target}

echo "== building engine .so + daemon (via the E2E script) =="
sh "$SERVER/tests/e2e/container_e2e.sh"

# The version the mounted tree declares, e.g. 3.2.20261217.
BGSAGE_VERSION=$(sed -n 's/^version = "\([^"]*\)".*$/\1/p' "$BGSAGE/pyproject.toml")
[ -n "$BGSAGE_VERSION" ] || { echo "cannot read the bgsage version from $BGSAGE/pyproject.toml" >&2; exit 1; }

echo "== installing the Python referee (bgsage $BGSAGE_VERSION wheel + bgsage-worker) =="
apt-get install -y -qq python3-pip python3-venv >/dev/null
python3 -m venv /tmp/parity-venv
. /tmp/parity-venv/bin/activate
# The worker is copied so its editable install never writes into the mount.
cp -r "$WORKER" /tmp/bgsage-worker
pip install --quiet "bgsage==$BGSAGE_VERSION" /tmp/bgsage-worker pytest

echo "== running parity suite =="
export PARITY_SERVER_BIN="$CARGO_TARGET_DIR/release/sage-engine"
export PARITY_CAPI_LIB="$CAPI_BUILD/libbgsage_capi.so"
export PARITY_MODEL="$BGSAGE/models/sl_s13_cubeful.dcfn"
python -m pytest "$SERVER/tests/parity/test_parity.py" -q -p no:cacheprovider
