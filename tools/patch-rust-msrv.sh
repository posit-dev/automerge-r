#!/bin/sh
# ============================================================================
# MSRV Patch Script for Automerge Rust Dependencies
# ============================================================================
#
# This script reduces the Minimum Supported Rust Version (MSRV) from 1.90 to
# 1.85 by downgrading dependencies and patching sources that require Rust
# 1.86+.
#
# IMPORTANT: These patches have already been applied to the source files and
# vendored dependencies in this package. This script is kept for reference
# and for use when updating the bundled Automerge Rust source.
#
# When updating automerge (src/automerge/rust/):
#   1. Update the Rust source from upstream
#   2. Run ./tools/patch-sources.sh (generates Cargo.toml, drops CMake)
#   3. Run this script: ./tools/patch-rust-msrv.sh src/automerge/rust
#   4. Run vendor script: ./tools/vendor-deps.sh
#
# Dependency changes:
#   smol_str:   0.3 -> 0.2   (MSRV 1.89 -> 1.56)
#   sha2:       pin =0.11.0, default-features = false (0.11.3 needs
#               slice_as_chunks (1.88) and target_feature_11 (1.86))
#   cbindgen:   add default-features = false (removes clap CLI dependency)
#
# rand is left at upstream defaults: rand 0.10's std_rng/sys_rng features
# (required by the anonymize module) only pull chacha20 and getrandom; the
# rand_chacha/ppv-lite86/zerocopy chain the previous patch avoided is gone.
#
# Source patches (is_multiple_of() is stable since Rust 1.87):
#   automerge/src/change_graph.rs
#   hexane/src/bool.rs
#
# Patterns target the automerge 0.13.0 upstream Cargo.toml dependency lines
# (sha2 0.11.3). Update the patterns if the upstream pins change.
#
# Note: tempfile is pinned to 3.3.0 in vendor-deps.sh to use winapi
# instead of windows-sys (smaller dependency footprint)
#
# ============================================================================

set -e

RUST_DIR="$1"

if [ -z "$RUST_DIR" ]; then
    echo "Usage: $0 <path-to-rust-dir>"
    exit 1
fi

if [ ! -d "$RUST_DIR" ]; then
    echo "Error: Directory not found: $RUST_DIR"
    exit 1
fi

# Portable sed -i (works on both macOS and Linux)
sedi() {
    if [ "$(uname)" = "Darwin" ]; then
        sed -i '' "$@"
    else
        sed -i "$@"
    fi
}

# Patch automerge/Cargo.toml
CARGO_AUTOMERGE="$RUST_DIR/automerge/Cargo.toml"
if [ -f "$CARGO_AUTOMERGE" ]; then
    # Lower the declared MSRV from upstream's 1.90 to 1.85 (cargo refuses to
    # build a crate whose rust-version exceeds the installed toolchain).
    sedi 's/^rust-version = "1.90.0"$/rust-version = "1.85.0"/' "$CARGO_AUTOMERGE"
    sedi 's/smol_str = { version = "0.3"/smol_str = { version = "0.2"/' "$CARGO_AUTOMERGE"
    # Pin sha2 to 0.11.0 (0.11.3 does not compile on Rust 1.85); disable
    # default features (no OID support needed)
    sedi 's/^sha2 = "0.11.3"$/sha2 = { version = "=0.11.0", default-features = false }/' "$CARGO_AUTOMERGE"
fi

# Patch hexane/Cargo.toml (vendored path dependency)
CARGO_HEXANE="$RUST_DIR/hexane/Cargo.toml"
if [ -f "$CARGO_HEXANE" ]; then
    sedi 's/^rust-version = "1.90.0"$/rust-version = "1.85.0"/' "$CARGO_HEXANE"
fi

# Patch automerge-c/Cargo.toml (generated from the template by patch-sources.sh)
CARGO_AUTOMERGE_C="$RUST_DIR/automerge-c/Cargo.toml"
if [ -f "$CARGO_AUTOMERGE_C" ]; then
    sedi 's/smol_str = "0.3"/smol_str = "0.2"/' "$CARGO_AUTOMERGE_C"
    sedi 's/cbindgen = "\^0.29"/cbindgen = { version = "^0.29", default-features = false }/' "$CARGO_AUTOMERGE_C"
fi

# Replace is_multiple_of() uses (stabilized in Rust 1.87)
CHANGE_GRAPH="$RUST_DIR/automerge/src/change_graph.rs"
if [ -f "$CHANGE_GRAPH" ]; then
    sedi 's/\.0\.is_multiple_of(CACHE_STEP)/.0 % CACHE_STEP == 0/' "$CHANGE_GRAPH"
fi
BOOL_RS="$RUST_DIR/hexane/src/bool.rs"
if [ -f "$BOOL_RS" ]; then
    sedi 's/a_segments\.is_multiple_of(2)/a_segments % 2 == 0/' "$BOOL_RS"
    sedi 's/!self\.run_index\.is_multiple_of(2)/self.run_index % 2 != 0/' "$BOOL_RS"
fi

# Remove Cargo.lock to allow fresh dependency resolution
if [ -f "$RUST_DIR/Cargo.lock" ]; then
    rm -f "$RUST_DIR/Cargo.lock"
fi

echo "MSRV patch applied successfully (target: Rust 1.85)"
