"""Draw digits and test the saved model: python3 draw_digit.py.

Uses NumPy and Python's built-in Tkinter GUI; no TensorFlow or retraining.
"""

from pathlib import Path
import tkinter as tk
from tkinter import messagebox, ttk

import numpy as np

from neuralnet import forward, softmax


MODEL_PATH = Path(__file__).with_name("digit_model.npz")


def load_model(path=MODEL_PATH):
    with np.load(path, allow_pickle=False) as model:
        W, b = model["W"].copy(), model["b"].copy()
    if W.shape != (10, 784) or b.shape != (10,):
        raise ValueError("Expected weights shaped (10, 784) and biases shaped (10,).")
    if not (np.isfinite(W).all() and np.isfinite(b).all()):
        raise ValueError("The saved model contains invalid numbers.")
    return W, b


def prepare_drawing(pixels, center=True):
    """Keep binary pixels; optionally fit ink into 20x20 and center its mass."""
    pixels = (np.asarray(pixels) > 0).astype(np.float32)
    if pixels.shape != (28, 28):
        raise ValueError("A drawing must be 28 by 28 pixels.")
    if not center or not pixels.any():
        return pixels.copy()

    rows, cols = np.nonzero(pixels)
    cropped = pixels[rows.min():rows.max() + 1, cols.min():cols.max() + 1]
    height, width = cropped.shape
    scale = 20 / max(height, width)
    new_h, new_w = max(1, round(height * scale)), max(1, round(width * scale))
    # Nearest-neighbor resizing keeps the input strictly binary.
    iy = np.minimum(((np.arange(new_h) + 0.5) * height / new_h).astype(int), height - 1)
    ix = np.minimum(((np.arange(new_w) + 0.5) * width / new_w).astype(int), width - 1)
    resized = cropped[iy[:, None], ix[None, :]]
    if not resized.any():
        return np.zeros((28, 28), dtype=np.float32)
    rows, cols = np.nonzero(resized)
    top = int(np.clip(round(13.5 - rows.mean()), 0, 28 - new_h))
    left = int(np.clip(round(13.5 - cols.mean()), 0, 28 - new_w))
    result = np.zeros((28, 28), dtype=np.float32)
    result[top:top + new_h, left:left + new_w] = resized
    return result


class DigitWindow:
    CELL = 14

    def __init__(self, root, W, b):
        self.root, self.W, self.b = root, W, b
        self.pixels = np.zeros((28, 28), dtype=np.float32)
        self.last_point = None
        root.title("Handwritten digit tester")
        root.resizable(False, False)

        frame = ttk.Frame(root, padding=20)
        frame.grid()
        ttk.Label(frame, text="Draw one digit (0–9)", font=("Helvetica", 20, "bold")).grid(
            row=0, column=0, columnspan=2, sticky="w")
        ttk.Label(frame, text="Drag to draw. Release to predict. Press C to clear.").grid(
            row=1, column=0, columnspan=2, sticky="w", pady=(4, 14))

        self.canvas = tk.Canvas(frame, width=392, height=392, bg="black", highlightthickness=0)
        self.canvas.grid(row=2, column=0, rowspan=4, padx=(0, 24))
        self.cells = self.make_cells(self.canvas, self.CELL)
        self.canvas.bind("<Button-1>", self.start_stroke)
        self.canvas.bind("<B1-Motion>", self.continue_stroke)
        root.bind("<ButtonRelease-1>", self.end_stroke)

        side = ttk.Frame(frame)
        side.grid(row=2, column=1, sticky="n")
        ttk.Label(side, text="What the model sees · 28 × 28").pack(anchor="w")
        self.preview = tk.Canvas(side, width=168, height=168, bg="black", highlightthickness=0)
        self.preview.pack(anchor="w", pady=8)
        self.preview_cells = self.make_cells(self.preview, 6)
        self.result = tk.StringVar(value="Draw a digit")
        ttk.Label(side, textvariable=self.result, font=("Helvetica", 22, "bold")).pack(anchor="w", pady=8)
        self.details = tk.StringVar(value="")
        ttk.Label(side, textvariable=self.details, justify="left").pack(anchor="w")
        self.center = tk.BooleanVar(value=True)
        ttk.Checkbutton(side, text="Fit and center drawing", variable=self.center,
                        command=self.classify).pack(anchor="w", pady=(20, 8))
        ttk.Button(side, text="Predict", command=self.classify).pack(fill="x", pady=4)
        ttk.Button(side, text="Clear", command=self.clear).pack(fill="x", pady=4)
        ttk.Label(frame, text="Loaded digit_model.npz • predictions use your forward and softmax functions").grid(
            row=6, column=0, columnspan=2, sticky="w", pady=(16, 0))
        root.bind("c", lambda event: self.clear())
        root.bind("C", lambda event: self.clear())
        root.bind("<Return>", lambda event: self.classify())

    @staticmethod
    def make_cells(canvas, size):
        return [canvas.create_rectangle(c * size, r * size, (c + 1) * size,
                                        (r + 1) * size, fill="black", outline="")
                for r in range(28) for c in range(28)]

    @staticmethod
    def paint(canvas, cells, pixels):
        for item, value in zip(cells, pixels.ravel()):
            canvas.itemconfigure(item, fill="white" if value else "black")

    def start_stroke(self, event):
        self.last_point = None
        self.continue_stroke(event)

    def continue_stroke(self, event):
        point = np.clip(np.array([event.x, event.y]) / self.CELL, 0, 27.999)
        start = point if self.last_point is None else self.last_point
        steps = max(1, int(np.linalg.norm(point - start) * 4) + 1)
        rows, cols = np.mgrid[:28, :28]
        for px, py in np.linspace(start, point, steps + 1):
            mask = (cols + 0.5 - px) ** 2 + (rows + 0.5 - py) ** 2 <= 1.1 ** 2
            self.pixels[mask] = 1
        self.last_point = point
        self.paint(self.canvas, self.cells, self.pixels)
        self.result.set("Drawing…")
        self.details.set("")

    def end_stroke(self, event):
        if self.last_point is not None:
            self.last_point = None
            self.classify()

    def classify(self):
        pixels = prepare_drawing(self.pixels, self.center.get())
        self.paint(self.preview, self.preview_cells, pixels)
        if not pixels.any():
            self.result.set("Draw a digit")
            self.details.set("")
            return
        # Row-major flattening matches prepare_images in neuralnet.py.
        x = pixels.reshape(784)
        probabilities = softmax(forward(x, self.W, self.b))
        top = np.argsort(probabilities)[::-1][:3]
        self.result.set(f"Prediction: {top[0]}")
        self.details.set("Model probabilities\n" + "\n".join(
            f"Digit {digit}: {probabilities[digit]:.1%}" for digit in top))

    def clear(self):
        self.last_point = None
        self.pixels.fill(0)
        self.paint(self.canvas, self.cells, self.pixels)
        self.classify()


def main():
    root = tk.Tk()
    root.withdraw()
    try:
        W, b = load_model()
    except (OSError, ValueError, KeyError) as exc:
        messagebox.showerror("Could not load trained model",
                             f"{exc}\n\nPlace digit_model.npz beside draw_digit.py.")
        root.destroy()
        return
    DigitWindow(root, W, b)
    root.deiconify()
    root.mainloop()


if __name__ == "__main__":
    main()
