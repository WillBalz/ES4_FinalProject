#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

# Upload the most recently built bitstream.
"$HOME/.apio/packages/oss-cad-suite/bin/iceprog" \
    .apio-flappy/hardware.bin