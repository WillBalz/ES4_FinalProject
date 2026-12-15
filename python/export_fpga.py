"""
- weights and biases are represented by round(float_value * 64) for quantization
- weights are signed 8-bit and biases are signed 16-bit
- hex files are two's complement
"""

import argparse
import json
from pathlib import Path

import numpy as np


ROOT = Path(__file__).resolve().parent
SCALE = 64

# quantize the weights / biases by scaling and then rounding
def quantize(values, bits):
    values = np.asarray(values, dtype=np.float64)
    if not np.isfinite(values).all():
        raise ValueError("NaN or infinity appeared")
    integers = np.rint(values * SCALE)
    return integers.astype(np.int64)

# values.ravel() flattens the matrix of weights one by one
# then the rest of the function orders the weights and biases into memory.
# for weights, address = digit * 784 + pixel and we preserve the low 8 or 16 bits
# mask keeps the right number of bits
# and finally the format becomes each block of 784 bits corresponds
# to the weights for one digit
def write_hex(path, values, bits):
    mask = (1 << bits) - 1
    digits = bits // 4
    path.write_text("".join(f"{int(v) & mask:0{digits}X}\n" for v in values.ravel()),
                    encoding="ascii")

# undoes the encoding from write_hex for testing 
def read_hex(path, bits, shape):
    # read the exported bit patterns back as signed integers for validation
    values = np.array([int(line, 16) for line in path.read_text().splitlines()],
                      dtype=np.int64)
    values = np.where(values >= (1 << (bits - 1)), values - (1 << bits), values)
    return values.reshape(shape)

# checks whether the quantization changed results
# by evaluating each image with the read_hex values as well as the original floats
def evaluate(mnist_path, W, b, W_int, b_int):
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

#  gets one set of 784 weights and 1 bias for each of the 10 digits
# writes the roms and then reads them back and compares accuracy 
# with floats
def main():
    parser = argparse.ArgumentParser(description=__doc__,
                                    formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--model", type=Path, default=ROOT / "digit_model.npz")
    parser.add_argument("--out-dir", type=Path, default=ROOT / "fpga")
    parser.add_argument("--mnist", type=Path, help="local MNIST .npz to check accuracy")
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
    # literal min/max possible scores for any "image" per digit
    minimum = np.minimum(W_loaded, 0).sum(axis=1) + b_loaded
    maximum = np.maximum(W_loaded, 0).sum(axis=1) + b_loaded
    if args.mnist is not None:
        evaluate(args.mnist.expander(), W, b, W_loaded, b_loaded)
    print(f"weight address = digit * 784 + pixel, and both arrays are scaled by {SCALE}.")


if __name__ == "__main__":
    main()
