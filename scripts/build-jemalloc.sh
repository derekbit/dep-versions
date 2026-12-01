#!/bin/bash
set -euo pipefail

if [ "$#" -ne 2 ]; then
    echo "Illegal number of parameters"
    exit 1
fi

MAIN_DIR=$(dirname $(dirname $(realpath $0)))

REPO_OVERRIDE="$1"
COMMIT_ID_OVERRIDE="$2"
SRC_DIR="/usr/src/jemalloc"

# Fetch repo and commit ID from versions.json, with optional overrides
JEMALLOC_REPO=$(jq -r '.["jemalloc"].repo' ${MAIN_DIR}/versions.json)
JEMALLOC_COMMIT_ID=$(jq -r '.["jemalloc"].commit' ${MAIN_DIR}/versions.json)

# Apply overrides if provided
if [[ -n "$REPO_OVERRIDE" ]]; then
    JEMALLOC_REPO="$REPO_OVERRIDE"
fi

if [[ -n "$COMMIT_ID_OVERRIDE" ]]; then
    JEMALLOC_COMMIT_ID="$COMMIT_ID_OVERRIDE"
fi

# Clone and checkout repository
git clone "$JEMALLOC_REPO" "$SRC_DIR"
cd "$SRC_DIR"
git checkout "$JEMALLOC_COMMIT_ID"

# Build and install into /usr/local/lib64 so it is copied to the release stage.
# Disable 64-bit virtual address retention (retain:false) to avoid slow exit_mmap()
# page-table walks on LA57 (57-bit VA) kernels when containers terminate.
export CC="/usr/bin/gcc-14" CXX="/usr/bin/g++-14"
./autogen.sh --prefix=/usr/local --libdir=/usr/local/lib64 \
             --with-malloc-conf="retain:false,tcache_max:262144,dirty_decay_ms:5000,muzzy_decay_ms:5000"
make -j$(nproc)
make install_bin install_include install_lib
ldconfig
