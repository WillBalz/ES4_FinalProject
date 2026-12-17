# neuralnet.py takes care of training and testing the neural network
# the image goes into a hidden layer (ReLU), and then the hidden layer goes to 10 digit scores
#
# py neuralnet.py                           28x28 images, 12 hidden units (default, 9,592 bytes)
# py neuralnet.py --input 14 --hidden 48    14x14 images, 48 hidden units (10,024 bytes)
# py neuralnet.py --out other_name.npz      saves the model somewhere else
#
# it has to fit on the FPGA, where every weight is 1 byte
# each hidden unit has one weight per pixel plus one per digit, so 28x28 can't have as many of them
import argparse
import urllib.request
from pathlib import Path

import numpy as np

OUT = 10
MNIST_URL = "https://storage.googleapis.com/tensorflow/tf-keras-datasets/mnist.npz"
MNIST_PATH = Path(__file__).with_name("mnist.npz")
MODEL_PATH = Path(__file__).with_name("digit_model.npz")
EMNIST_PATH = Path(__file__).with_name("emnist_digits.npz")


# shrinks 28x28 images down to 14x14
# every 2x2 block becomes one pixel, and it counts as ink if any of the 4 pixels had ink
def pool(ink):
    # the reshape splits each image into 14 rows of 2 by 14 columns of 2
    # so axes 2 and 4 are the pixels inside of each block
    ink = np.asarray(ink, dtype=bool).reshape(-1, 14, 2, 14, 2)
    return ink.max(axis=(2, 4)).reshape(-1, 196).astype(np.float32)


# turns each image into one long row of 1.0s and 0.0s, 784 of them (or 196 if it gets pooled)
def flatten_ink(ink, size):
    if size == 14:
        return pool(ink)
    if size == 28:
        return np.asarray(ink, dtype=np.float32).reshape(-1, 784)
    raise ValueError("Input size must be 28 or 14.")


# takes the grayscale images (0 to 255) and changes all pixels to strictly ink or no ink
# then flattens them
def prepare_images(images, size):
    return flatten_ink(np.asarray(images) > 127, size)


def input_size(W1):
    # W1 has one column per pixel so its shape tells us which size the model was trained on
    return {784: 28, 196: 14}[W1.shape[1]]


def forward(X, W1, b1, W2, b2):
    # these shapes are for the default 28x28 with 12 hidden units
    # X is a batch of images with one per row, so X (batch, 784)
    # each hidden unit has 784 weights (one per pixel) and a bias, so W1 (12, 784) and b1 (12,)
    # each digit has 12 weights (one per hidden unit) and a bias, so W2 (10, 12) and b2 (10,)
    # the maximum is the ReLU, it turns anything negative into 0
    h = np.maximum(0, X @ W1.T + b1)
    return h, h @ W2.T + b2


def softmax(scores):
    # convert the ten scores into ten probabilities that sum to 1
    # subtracting the highest score first keeps exp from overflowing
    e = np.exp(scores - scores.max(axis=-1, keepdims=True))
    return e / e.sum(axis=-1, keepdims=True)


def predict(X, W1, b1, W2, b2):
    # softmax is unnecessary to find which score is largest
    # atleast_2d makes it work for a single image too
    return np.argmax(forward(np.atleast_2d(X), W1, b1, W2, b2)[1], axis=1)


def load_mnist(path=MNIST_PATH):
    # downloads mnist the first time (same file that keras uses) and reads the saved copy after that
    path = Path(path)
    if not path.exists():
        print(f"Downloading MNIST to {path} ...")
        urllib.request.urlretrieve(MNIST_URL, path)
    with np.load(path, allow_pickle=False) as d:
        return d["x_train"], d["y_train"], d["x_test"], d["y_test"]


# emnist images are often stored transposed (rows and columns swapped) compared to mnist
# to check, this compares the average emnist image to the average mnist image both ways
# and flips all of them if the transposed version is a better match
def fix_orientation(images, reference):
    ref = reference.astype(np.float64).mean(axis=0).ravel()
    avg = images[:5000].astype(np.float64).mean(axis=0)
    as_is = np.corrcoef(avg.ravel(), ref)[0, 1]
    flipped = np.corrcoef(avg.T.ravel(), ref)[0, 1]
    if flipped > as_is:
        print("EMNIST images are transposed; flipping them to match MNIST.")
        return images.transpose(0, 2, 1).copy()
    return images


EMNIST_ZIP_URL = "https://biometrics.nist.gov/cs_links/EMNIST/gzip.zip"
# this is where the emnist package looks for the zip
EMNIST_ZIP_CACHE = Path.home() / ".cache" / "emnist" / "emnist.zip"


# the download links built into the emnist package are out of date
# and sometimes it saves a web page instead of the actual dataset
# so this deletes the bad file if there is one and gets the real zip from NIST
def ensure_emnist_zip():
    import zipfile
    if EMNIST_ZIP_CACHE.exists() and zipfile.is_zipfile(EMNIST_ZIP_CACHE):
        return
    if EMNIST_ZIP_CACHE.exists():
        print(f"Removing bad EMNIST download ({EMNIST_ZIP_CACHE.stat().st_size:,} bytes, not a zip)")
        EMNIST_ZIP_CACHE.unlink()
    EMNIST_ZIP_CACHE.parent.mkdir(parents=True, exist_ok=True)
    # downloads to a .part file first so a half finished download never gets used as the real one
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


# emnist digits has 240,000 training images and 40,000 test images, all 28x28 like mnist
# the first run downloads it, which is slow (about 0.5 GB and it needs pip install emnist)
# then just the digits get saved to emnist_digits.npz so it doesn't have to do that again
# returns None if the emnist package isn't installed
def load_emnist_digits(reference, path=EMNIST_PATH):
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


# loads the saved weights and biases, and makes sure they are usable before returning them
def load_model(path=MODEL_PATH):
    with np.load(path, allow_pickle=False) as m:
        # the old version only had one layer, so its file has no W1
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
    # weights are 1 byte each, hidden biases are 2 bytes, and the 10 output biases are 4 bytes
    n_bytes = HID * (IN + OUT) + 2 * HID + 4 * OUT
    print(f"Model: {size}x{size} = {IN} inputs -> {HID} hidden -> {OUT}; "
          f"FPGA size ~{n_bytes:,} bytes ({n_bytes / 1024:.1f} KB)")

    x_tr, y_tr, x_te, y_te = load_mnist()
    X, y_tr, Xt = prepare_images(x_tr, size), y_tr.astype(np.int64), prepare_images(x_te, size)

    # mnist only has 60,000 training images, so adding emnist makes it 300,000
    # the mnist test images stay separate so the accuracy can be compared to earlier runs
    emnist_test = None
    em = None if args.no_emnist else load_emnist_digits(x_tr)
    if em is not None:
        X = np.concatenate([X, prepare_images(em[0], size)])
        y_tr = np.concatenate([y_tr, em[1]])
        emnist_test = (prepare_images(em[2], size), em[3])
    print(f"Training on {len(X):,} images")

    # all the weights start out as random numbers and the biases start at 0
    # the sqrt part scales them based on how many inputs the layer has (called He initialization)
    rng = np.random.default_rng(42)
    W1 = (rng.normal(0, 1, (HID, IN)) * np.sqrt(2 / IN)).astype(np.float32)
    b1 = np.zeros(HID, np.float32)
    W2 = (rng.normal(0, 1, (OUT, HID)) * np.sqrt(2 / HID)).astype(np.float32)
    b2 = np.zeros(OUT, np.float32)

    # the weights get updated after every 64 images instead of after every single one
    lr, epochs, batch = 0.1, args.epochs, 64
    for epoch in range(epochs):
        # each epoch is one pass through the training set, but shuffled
        order = rng.permutation(len(X))
        for s in range(0, len(X), batch):
            idx = order[s:s + batch]
            xb, yb = X[idx], y_tr[idx]
            h, scores = forward(xb, W1, b1, W2, b2)
            # d2 is the error for each score, which is the probability it gave minus what it should be
            # (1 for the correct digit and 0 for the others), then averaged over the batch
            d2 = softmax(scores)
            d2[np.arange(len(yb)), yb] -= 1
            d2 /= len(yb)
            # d1 is the error for each hidden unit, found by sending d2 backwards through W2
            # units that the ReLU set to 0 didn't affect the scores, so they get no error
            d1 = (d2 @ W2) * (h > 0)
            W2 -= lr * d2.T @ h
            b2 -= lr * d2.sum(axis=0)
            W1 -= lr * d1.T @ xb
            b1 -= lr * d1.sum(axis=0)
        # take smaller steps each epoch
        lr *= 0.85
        acc = np.mean(predict(Xt, W1, b1, W2, b2) == y_te)
        line = f"Epoch {epoch + 1}/{epochs}: MNIST test {acc:.2%}"
        if emnist_test is not None:
            line += f", EMNIST test {np.mean(predict(emnist_test[0], W1, b1, W2, b2) == emnist_test[1]):.2%}"
        print(line)

    # these learned numbers are what get transferred to the FPGA
    np.savez(args.out, W1=W1, b1=b1, W2=W2, b2=b2)
    print(f"Saved W1, b1, W2, b2 to {args.out.name}")


if __name__ == "__main__":
    main()
