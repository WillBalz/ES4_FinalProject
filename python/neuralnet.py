"""
Setup: python -m pip install numpy tensorflow
Run:   python neuralnet.py
"""

import numpy as np


def forward(x, W, b):
    """One image: x (784,), W (10, 784), b (10,) -> scores (10,)."""    
    return (W @ x + b)

def softmax(scores):
    """Convert ten scores into ten probabilities that sum to 1."""
    highest = max(scores)
    subtracted = [x - highest for x in scores]
    ex = [np.exp(y) for y in subtracted]
    s = sum(ex)
    return np.array([z / s for z in ex])


def train_one(x, label, W, b, learning_rate):
    """Update W and b in place using one labeled training image."""
    probabilities = softmax(forward(x, W, b))

    error = probabilities.copy()
    error[label] -= 1
    dW = np.outer(error, x)
    W -= learning_rate * dW
    b -= learning_rate * error


def predict(x, W, b):
    # Softmax isn't needed to find which score is largest.
    return int(np.argmax(forward(x, W, b)))


def prepare_images(images):
    return (images > 127).astype(np.float32).reshape(-1, 784)


def main():
    from tensorflow.keras.datasets import mnist

    (train_images, train_labels), (test_images, test_labels) = mnist.load_data()
    train_images = prepare_images(train_images)
    test_images = prepare_images(test_images)

    rng = np.random.default_rng(42)
    W = rng.normal(0, 0.01, size=(10, 784)).astype(np.float32)
    b = np.zeros(10, dtype=np.float32)
    learning_rate = 0.01
    epochs = 5

    for epoch in range(epochs):
        # An epoch is one pass through the training set, shuffled each time.
        for i in rng.permutation(len(train_images)):
            train_one(train_images[i], int(train_labels[i]), W, b, learning_rate)
        print(f"Finished epoch {epoch + 1}/{epochs}")

    # Test on images that were never used for weight updates.
    predictions = np.array([predict(x, W, b) for x in test_images])
    accuracy = np.mean(predictions == test_labels)
    print(f"Test accuracy: {accuracy:.1%}")

    # These learned numbers are what you eventually transfer to the FPGA.
    np.savez("digit_model.npz", W=W, b=b)
    print("Saved weights and biases to digit_model.npz")
    
if __name__ == "__main__":
    main()
