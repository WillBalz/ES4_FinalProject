# ES4_FinalProject
Code for William/Adam/Jerry/Kevin's project

## Flappy Bird build and upload

From this repository's root, run:

```sh
python3 flappy.py build    # Compile and check timing; does not program the board.
python3 flappy.py upload   # Build changed sources, then program the connected board.
python3 flappy.py clean    # Remove generated Apio outputs if a fresh build is needed.
```

Edit the original modules under `fpga/` and `NES/`. The helper automatically
refreshes the required files in `.apio-flappy/` before each command; do not edit
those generated copies. The old sibling `flappy_test` folder is no longer used
by this workflow. There is no need to copy files by hand or clean before every
build. `python3 flappy.py prepare` refreshes the inputs without running Apio.

The source list is `SOURCES` in `flappy.py`. Add new modules there as the project
grows. `flappy.apio.ini` selects the UPduino v3.1, `top` module, `top.pcf`, and
25.125 MHz timing target. The pin map comes from `fpga/controls/top.pcf`.
Only the listed files are included: the old cursor demo and neural-network
modules are not compiled into this test.

Apio converts HDL into an FPGA circuit, places/routes it, checks timing, and
packs a bitstream. `upload` also writes that bitstream to the board; the FPGA
then runs the circuit without a computer process staying open. Outputs are in
`.apio-flappy/_build/default/`.
