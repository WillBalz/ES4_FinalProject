# neuralnet.py trains and tests the digit network:
#   28x28 image with 0/1 ink (optional 2x2 OR pooling to 14x14)
#   HIDDEN units (ReLU) to 10 digit scores
#
#   py neuralnet.py                          28x28 input, 12 hidden  (default, ~9.6 KB)
#   py neuralnet.py --input 14 --hidden 48   14x14 input, 48 hidden  (~9.9 KB)
#   py neuralnet.py --out other_name.npz     save somewhere else
#
# Weights per hidden unit = inputs + 10, at 1 byte each on the FPGA.
import argparse
import urllib.request
from pathlib import Path

import numpy as np

OUT = 10
MNIST_URL = "https://storage.googleapis.com/tensorflow/tf-keras-datasets/mnist.npz"
MNIST_PATH = Path(__file__).with_name("mnist.npz")
MODEL_PATH = Path(__file__).with_name("digit_model.npz")
EMNIST_PATH = Path(__file__).with_name("emnist_digits.npz")


def pool(ink):
    # ink: (..., 28, 28) booleans. A 14x14 pixel is ink if any pixel in its 2x2 block is.
    ink = np.asarray(ink, dtype=bool).reshape(-1, 14, 2, 14, 2)
    return ink.max(axis=(2, 4)).reshape(-1, 196).astype(np.float32)


def flatten_ink(ink, size):
    # (..., 28, 28) booleans -> (count, size*size) of 0.0 / 1.0, pooling if size is 14
    if size == 14:
        return pool(ink)
    if size == 28:
        return np.asarray(ink, dtype=np.float32).reshape(-1, 784)
    raise ValueError("Input size must be 28 or 14.")


def prepare_images(images, size):
    # grayscale 0..255 MNIST images -> (count, size*size) array of 0.0 / 1.0
    return flatten_ink(np.asarray(images) > 127, size)


def input_size(W1):
    # 784 inputs -> 28x28 model, 196 inputs -> 14x14 model
    return {784: 28, 196: 14}[W1.shape[1]]


def forward(X, W1, b1, W2, b2):
    # X: (batch, inputs). Returns hidden activations (batch, hidden) and scores (batch, 10).
    h = np.maximum(0, X @ W1.T + b1)
    return h, h @ W2.T + b2


def softmax(scores):
    # convert scores into probabilities that sum to 1 (along the last axis)
    e = np.exp(scores - scores.max(axis=-1, keepdims=True))
    return e / e.sum(axis=-1, keepdims=True)


def predict(X, W1, b1, W2, b2):
    return np.argmax(forward(np.atleast_2d(X), W1, b1, W2, b2)[1], axis=1)


def load_mnist(path=MNIST_PATH):
    # downloads the same file Keras uses once, then reads it locally
    path = Path(path)
    if not path.exists():
        print(f"Downloading MNIST to {path} ...")
        urllib.request.urlretrieve(MNIST_URL, path)
    with np.load(path, allow_pickle=False) as d:
        return d["x_train"], d["y_train"], d["x_test"], d["y_test"]


def fix_orientation(images, reference):
    """EMNIST is often stored transposed relative to MNIST. Compare the average
    image of each with MNIST's average and transpose if that matches better."""
    ref = reference.astype(np.float64).mean(axis=0).ravel()
    avg = images[:5000].astype(np.float64).mean(axis=0)
    as_is = np.corrcoef(avg.ravel(), ref)[0, 1]
    flipped = np.corrcoef(avg.T.ravel(), ref)[0, 1]
    if flipped > as_is:
        print("EMNIST images are transposed; flipping them to match MNIST.")
        return images.transpose(0, 2, 1).copy()
    return images


EMNIST_ZIP_URL = "https://biometrics.nist.gov/cs_links/EMNIST/gzip.zip"
EMNIST_ZIP_CACHE = Path.home() / ".cache" / "emnist" / "emnist.zip"   # where the emnist package looks


def ensure_emnist_zip():
    """The emnist package's built-in links are stale and can save a web page
    instead of the dataset. Delete such a file and fetch the real zip from NIST."""
    import zipfile
    if EMNIST_ZIP_CACHE.exists() and zipfile.is_zipfile(EMNIST_ZIP_CACHE):
        return
    if EMNIST_ZIP_CACHE.exists():
        print(f"Removing bad EMNIST download ({EMNIST_ZIP_CACHE.stat().st_size:,} bytes, not a zip)")
        EMNIST_ZIP_CACHE.unlink()
    EMNIST_ZIP_CACHE.parent.mkdir(parents=True, exist_ok=True)
    partial = EMNIST_ZIP_CACHE.with_suffix(".part")
    print(f"Downloading EMNIST (~560 MB, first time only) from {EMNIST_ZIP_URL}")

    def progress(blocks, block_size, total):
        if total > 0:
            print(f"\r  {min(blocks * block_size, total) / 1e6:.0f} / {total / 1e6:.0f} MB", end="")

    manual = ("Download it in your browser from\n  " + EMNIST_ZIP_URL +
              "\n(or the 'Binary format' link on https://www.nist.gov/itl/products-and-services/emnist-dataset)"
              f"\nand save it as\n  {EMNIST_ZIP_CACHE}\nthen run neuralnet.py again. "
              "Or run `py neuralnet.py --no-emnist` to train on MNIST only.")
    try:
        urllib.request.urlretrieve(EMNIST_ZIP_URL, partial, progress)
    except OSError as exc:
        partial.unlink(missing_ok=True)
        raise SystemExit(f"\nEMNIST download failed ({exc}).\n{manual}")
    print()
    if not zipfile.is_zipfile(partial):
        partial.unlink()
        raise SystemExit(f"EMNIST download was not a zip file.\n{manual}")
    partial.replace(EMNIST_ZIP_CACHE)


def load_emnist_digits(reference, path=EMNIST_PATH):
    """EMNIST Digits: 240,000 train + 40,000 test images, 28x28 like MNIST.
    The first run downloads it with the `emnist` package (pip install emnist,
    roughly a 0.5 GB download) and caches just the digits in emnist_digits.npz.
    Returns (x_train, y_train, x_test, y_test), or None if unavailable."""
    path = Path(path)
    if not path.exists():
        try:
            import emnist
        except ImportError:
            print("EMNIST skipped: run `py -m pip install emnist` to add it.")
            return None
        ensure_emnist_zip()
        x_tr, y_tr = emnist.extract_training_samples("digits")
        x_te, y_te = emnist.extract_test_samples("digits")
        x_tr, x_te = fix_orientation(x_tr, reference), fix_orientation(x_te, reference)
        np.savez_compressed(path, x_train=x_tr, y_train=y_tr, x_test=x_te, y_test=y_te)
        print(f"Cached EMNIST Digits in {path.name}")
    with np.load(path, allow_pickle=False) as d:
        return d["x_train"], d["y_train"].astype(np.int64), d["x_test"], d["y_test"].astype(np.int64)


def load_model(path=MODEL_PATH):
    with np.load(path, allow_pickle=False) as m:
        if "W1" not in m.files:
            raise ValueError(f"{Path(path).name} is an old single-layer model; "
                             "run neuralnet.py to train the two-layer model.")
        params = tuple(m[k].copy() for k in ("W1", "b1", "W2", "b2"))
    hid, n_in = params[0].shape
    shapes = ((hid, n_in), (hid,), (OUT, hid), (OUT,))
    if n_in not in (784, 196) or tuple(p.shape for p in params) != shapes:
        raise ValueError(f"Unexpected model shapes {[p.shape for p in params]}.")
    if not all(np.isfinite(p).all() for p in params):
        raise ValueError("The saved model contains NaN or infinity.")
    return params


def main():
    parser = argparse.ArgumentParser(description="Train the digit network.")
    parser.add_argument("--no-emnist", action="store_true", help="train on MNIST only")
    parser.add_argument("--input", type=int, choices=(28, 14), default=28,
                        help="28 = full image, 14 = 2x2 OR pooling (default 28)")
    parser.add_argument("--hidden", type=int, default=12, help="hidden units (default 12)")
    parser.add_argument("--epochs", type=int, default=15)
    parser.add_argument("--out", type=Path, default=MODEL_PATH)
    args = parser.parse_args()
    size, HID = args.input, args.hidden
    IN = size * size
    n_bytes = HID * (IN + OUT) + 2 * HID + 4 * OUT
    print(f"Model: {size}x{size} = {IN} inputs -> {HID} hidden -> {OUT}; "
          f"FPGA size ~{n_bytes:,} bytes ({n_bytes / 1024:.1f} KB)")

    x_tr, y_tr, x_te, y_te = load_mnist()
    X, y_tr, Xt = prepare_images(x_tr, size), y_tr.astype(np.int64), prepare_images(x_te, size)

    # Add EMNIST Digits (4x more training images) unless told not to.
    # Testing stays on the MNIST test set so results compare with earlier runs.
    emnist_test = None
    em = None if args.no_emnist else load_emnist_digits(x_tr)
    if em is not None:
        X = np.concatenate([X, prepare_images(em[0], size)])
        y_tr = np.concatenate([y_tr, em[1]])
        emnist_test = (prepare_images(em[2], size), em[3])
    print(f"Training on {len(X):,} images")

    # start weights at random values scaled to each layer's input count (He init)
    rng = np.random.default_rng(42)
    W1 = (rng.normal(0, 1, (HID, IN)) * np.sqrt(2 / IN)).astype(np.float32)
    b1 = np.zeros(HID, np.float32)
    W2 = (rng.normal(0, 1, (OUT, HID)) * np.sqrt(2 / HID)).astype(np.float32)
    b2 = np.zeros(OUT, np.float32)

    # train on 64 images at a time; lower the learning rate a bit every epoch
    lr, epochs, batch = 0.1, args.epochs, 64
    for epoch in range(epochs):
        order = rng.permutation(len(X))
        for s in range(0, len(X), batch):
            idx = order[s:s + batch]
            xb, yb = X[idx], y_tr[idx]
            h, scores = forward(xb, W1, b1, W2, b2)
            d2 = softmax(scores)
            d2[np.arange(len(yb)), yb] -= 1      # gradient of the loss w.r.t. scores
            d2 /= len(yb)
            d1 = (d2 @ W2) * (h > 0)              # backpropagate through the ReLU
            W2 -= lr * d2.T @ h
            b2 -= lr * d2.sum(axis=0)
            W1 -= lr * d1.T @ xb
            b1 -= lr * d1.sum(axis=0)
        lr *= 0.85
        acc = np.mean(predict(Xt, W1, b1, W2, b2) == y_te)
        line = f"Epoch {epoch + 1}/{epochs}: MNIST test {acc:.2%}"
        if emnist_test is not None:
            line += f", EMNIST test {np.mean(predict(emnist_test[0], W1, b1, W2, b2) == emnist_test[1]):.2%}"
        print(line)

    np.savez(args.out, W1=W1, b1=b1, W2=W2, b2=b2)
    print(f"Saved W1, b1, W2, b2 to {args.out.name}")


if __name__ == "__main__":
    main()
