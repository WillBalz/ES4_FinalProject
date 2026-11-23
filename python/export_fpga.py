"""Export the trained NumPy model for the UPduino 3 / iCE40UP5K.

    python3 export_fpga.py
    python3 export_fpga.py --mnist ~/.keras/datasets/mnist.npz

Requires only NumPy. Does not train or modify digit_model.npz.
Outputs fpga/weights.mem, fpga/biases.mem, and fpga/model_format.json.

Both weights and biases represent round(float_value * 64). Weights are
signed 8-bit; biases are signed 16-bit. Hex files encode two's complement.
Use signed 32-bit accumulators and comparisons in your inference controller.
"""

import argparse
import json
from pathlib import Path

import numpy as np


ROOT = Path(__file__).resolve().parent
SCALE = 64


def quantize(values, bits):
    values = np.asarray(values, dtype=np.float64)
    if not np.isfinite(values).all():
        raise ValueError("Model contains NaN or infinity.")
    integers = np.rint(values * SCALE)
    low, high = -(1 << (bits - 1)), (1 << (bits - 1)) - 1
    if np.any(integers < low) or np.any(integers > high):
        raise ValueError(
            f"Model does not fit signed {bits}-bit values at scale {SCALE}; "
            "change the export format and matching RTL instead of silently clipping."
        )
    return integers.astype(np.int64)


def write_hex(path, values, bits):
    mask = (1 << bits) - 1
    digits = bits // 4
    # C order: all 784 weights for digit 0, then digit 1, ..., digit 9.
    path.write_text("".join(f"{int(v) & mask:0{digits}X}\n" for v in values.ravel()),
                    encoding="ascii")


def read_hex(path, bits, shape):
    """Read the exported bit patterns back as signed integers for validation."""
    values = np.array([int(line, 16) for line in path.read_text().splitlines()],
                      dtype=np.int64)
    if values.size != int(np.prod(shape)) or np.any(values >= (1 << bits)):
        raise ValueError(f"Unexpected contents in {path}")
    values = np.where(values >= (1 << (bits - 1)), values - (1 << bits), values)
    return values.reshape(shape)


def evaluate(mnist_path, W, b, W_int, b_int):
    # Evaluate the integers read back FROM THE FILES, not only in-memory values.
    with np.load(mnist_path, allow_pickle=False) as data:
        pixels = (data["x_test"] > 127).reshape(-1, 784)
        labels = data["y_test"]
    if not len(labels) or len(labels) != len(pixels):
        raise ValueError("MNIST test images and labels must have matching nonzero lengths.")
    floating = np.argmax(pixels.astype(np.float32) @ W.T + b, axis=1)
    integer = np.argmax(pixels.astype(np.int64) @ W_int.T + b_int, axis=1)
    result = {
        "test_images": int(len(labels)),
        "float_accuracy": float(np.mean(floating == labels)),
        "exported_accuracy": float(np.mean(integer == labels)),
        "changed_predictions": int(np.count_nonzero(floating != integer)),
    }
    print(f"Original accuracy: {result['float_accuracy']:.2%}")
    print(f"Exported accuracy: {result['exported_accuracy']:.2%}")
    print(f"Changed predictions: {result['changed_predictions']} / {len(labels)}")
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--model", type=Path, default=ROOT / "digit_model.npz")
    parser.add_argument("--out-dir", type=Path, default=ROOT / "fpga")
    parser.add_argument("--mnist", type=Path, help="Optional local MNIST .npz for accuracy checking")
    args = parser.parse_args()

    with np.load(args.model, allow_pickle=False) as model:
        W, b = model["W"], model["b"]
    if W.shape != (10, 784) or b.shape != (10,):
        raise ValueError("Expected W with shape (10, 784) and b with shape (10,).")
    W_int, b_int = quantize(W, 8), quantize(b, 16)
    args.out_dir.mkdir(parents=True, exist_ok=True)
    write_hex(args.out_dir / "weights.mem", W_int, 8)
    write_hex(args.out_dir / "biases.mem", b_int, 16)
    W_loaded = read_hex(args.out_dir / "weights.mem", 8, W.shape)
    b_loaded = read_hex(args.out_dir / "biases.mem", 16, b.shape)
    if not (np.array_equal(W_loaded, W_int) and np.array_equal(b_loaded, b_int)):
        raise RuntimeError("Export round-trip verification failed.")

    # Exact min/max possible scores for ANY binary image, per digit.
    minimum = np.minimum(W_loaded, 0).sum(axis=1) + b_loaded
    maximum = np.maximum(W_loaded, 0).sum(axis=1) + b_loaded
    metadata = {
        "source": args.model.name,
        "scale": SCALE,
        "fractional_bits": 6,
        "weights": {"file": "weights.mem", "count": 7840, "signed_bits": 8,
                    "address": "digit * 784 + pixel"},
        "biases": {"file": "biases.mem", "count": 10, "signed_bits": 16,
                   "address": "digit"},
        "encoding": "one two's-complement hexadecimal word per line",
        "logical_parameter_bytes": 7860,
        "recommended_signed_accumulator_bits": 32,
        "score_minimum_by_digit": minimum.tolist(),
        "score_maximum_by_digit": maximum.tolist(),
        "input": "image[pixel], pixel = row * 28 + column; image[0] is top-left; 1 is ink",
        "prediction": "largest signed score; on a tie select the lowest digit",
        "score_units": "64 times the floating-point score, approximately; no division needed for argmax",
    }
    if args.mnist is not None:
        metadata["verification"] = evaluate(args.mnist.expanduser(), W, b, W_loaded, b_loaded)
    (args.out_dir / "model_format.json").write_text(json.dumps(metadata, indent=2) + "\n")
    print(f"Exported and verified 7,840 weights and 10 biases in {args.out_dir}")
    print("Weight address = digit * 784 + pixel. Both arrays use scale 64.")


if __name__ == "__main__":
    main()
