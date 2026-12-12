#!/usr/bin/env bash
set -euo pipefail

# Work from the project directory, regardless of where this is invoked.
cd "$(dirname "$0")"

# Copy the project's explicit source and memory-file manifest.
python3 flappy.py prepare
cd .apio-flappy

fpga_tools="$HOME/.apio/packages/oss-cad-suite/bin"

# Synthesize for the UltraPlus device, using its hardware multiplier.
"$fpga_tools/yosys" -p \
  'read_verilog -sv *.sv; synth_ice40 -top top -nocarry -dsp -device u -json hardware.json'

# Placement and routing must meet the requested clock.
# set -e stops the script if this fails.
"$fpga_tools/nextpnr-ice40" \
  --up5k --package sg48 \
  --json hardware.json \
  --pcf top.pcf \
  --freq 25.125 \
  --asc hardware.asc \
  --report timing.json

# Produce the bitstream after successful routing and timing checks.
"$fpga_tools/icepack" hardware.asc hardware.bin

echo "Build passed: .apio-flappy/hardware.bin"