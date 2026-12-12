#!/usr/bin/env python3
"""Prepare the complete game sources and memory files, then run Apio."""
import argparse
from pathlib import Path
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parent
BUILD_PROJECT = ROOT / ".apio-flappy"

# Add future game modules here. Unrelated HDL is never copied into this build.
SOURCES = (
    "fpga/controls/top.sv",
    "fpga/controls/vga.sv",
    "fpga/controls/mypll.sv",
    "fpga/controls/top.pcf",
    "NES/controller_pair.sv",
    "fpga/flappy_bird/game_logic/gameLogic.sv",
    "fpga/flappy_bird/graphics/flappybird_render.sv",
    "fpga/flappy_bird/graphics/bird_sprite.sv",
    "fpga/flappy_bird/graphics/score_sprite.sv",
    "fpga/flappy_bird/graphics/result_banner.sv",
    "fpga/digit_drawing/graphics/draw_render.sv",
    "fpga/digit_drawing/graphics/draw_grid_sprite.sv",
    "fpga/digit_drawing/graphics/cursor_sprite.sv",
    "fpga/controls/image_buffer.sv",
    "fpga/digit_drawing/graphics/prediction_sprite.sv",
    "fpga/digit_drawing/logic/drawing_recognizer.sv",
    "fpga/neural_net/score_calculator/score_calculator.sv",
    "fpga/neural_net/score_calculator/model_rom.sv",
    # Math questions and scoring.
    "fpga/math/Q_Display.sv",
    "fpga/math/math_round.sv",
    # Shared font and postgame screens; do not also include bitmap.sv.
    "fpga/ui/font_rom.sv",
    "fpga/ui/name_entry.sv",
    "fpga/ui/leaderboard.sv",
    "fpga/ui/player_total.sv",
    "fpga/ui/postgame.sv",
)


# $readmemh resolves these names inside the staged Apio project.
MEMORY_FILES = (
    "fpga/neural_net/score_calculator/weights.mem",
    "fpga/neural_net/score_calculator/biases.mem",
    # Keep these together: all three use the same question ordering.
    "fpga/math/questions.mem",
    "fpga/math/answers.mem",
    "fpga/math/difficulty.mem",
)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", nargs="?", default="build",
                        choices=("prepare", "build", "upload", "clean", "lint", "report"))
    args, extra = parser.parse_known_args()
    inputs = [(ROOT / name, Path(name).name) for name in (*SOURCES, *MEMORY_FILES)]
    inputs.append((ROOT / "flappy.apio.ini", "apio.ini"))
    for source, _ in inputs:
        if not source.is_file():
            parser.error(f"Missing source: {source}")
    names = [name for _, name in inputs]
    if len(names) != len(set(names)):
        parser.error("Two source files have the same basename; update the build manifest.")

    BUILD_PROJECT.mkdir(exist_ok=True)
    # Refuse accidental extra HDL/pin files instead of silently compiling them.
    for path in BUILD_PROJECT.iterdir():
        if path.suffix in (".sv", ".v", ".pcf") and path.name not in names:
            parser.error(f"Unexpected build input: {path}; move it outside the generated folder.")
    updated = 0
    for source, name in inputs:
        target = BUILD_PROJECT / name
        if not target.exists() or target.read_bytes() != source.read_bytes():
            # copyfile gives changed contents a fresh timestamp for Apio's cache.
            shutil.copyfile(source, target)
            updated += 1
    print(f"Prepared complete game project: {BUILD_PROJECT} ({updated} files refreshed)", flush=True)
    if args.command == "prepare":
        return 0

    apio = shutil.which("apio")
    if apio is None and Path("/Applications/Apio/apio").is_file():
        apio = "/Applications/Apio/apio"
    if apio is None:
        parser.error("Apio was not found. Install it and add it to PATH.")
    command = [apio, args.command, "--project-dir", str(BUILD_PROJECT), *extra]
    print(f"Running: apio {args.command} --project-dir {BUILD_PROJECT}", flush=True)
    return subprocess.run(command, cwd=ROOT).returncode


if __name__ == "__main__":
    sys.exit(main())
