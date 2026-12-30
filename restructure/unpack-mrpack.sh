#!/usr/bin/env bash
# Unpacks a Modrinth .mrpack into an instance folder. Builds and runs the Rust tool in tools/unpack_mrpack.
# restructure/unpack-mrpack.sh --help lists the options. See restructure/README.md.
set -euo pipefail
DIR="$(cd "$(dirname "$0")/.." && pwd)"
cargo build --quiet --release --manifest-path "$DIR/tools/unpack_mrpack/Cargo.toml"
exec "$DIR/tools/unpack_mrpack/target/release/unpack-mrpack" "$@"
