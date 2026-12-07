# neuralnet.py takes care of training and testing the neural network

import numpy as np


def forward(x, W, b):
        # one image has 784 pixels x0 ... x783 x (,784)
        # there are 10 possible digits, each with 784 weights (one per pixel), so W (10, 784)
        # and there are 10 biases (one per digit) so b (10,) 
        # all of these contribute to a score for each digit, so scores (10,)
    # matrix multiplication / addition based on the above
    return (W @ x + b)

def softmax(scores):
    #convert ten scores into ten probabilities that sum to 1
    highest = max(scores)
    subtracted = [x - highest for x in scores]
    ex = [np.exp(y) for y in subtracted]
    s = sum(ex)
    return np.array([z / s for z in ex])


def train_one(x, label, W, b, learning_rate):
    # update W and b in place using one labeled training image
    probabilities = softmax(forward(x, W, b))

    error = probabilities.copy()
    error[label] -= 1
    dW = np.outer(error, x)
    W -= learning_rate * dW
    b -= learning_rate * error


def predict(x, W, b):
    # Softmax is unnecessary to find which score is largest
    return int(np.argmax(forward(x, W, b)))

# takes the grayscale images, changes all pixels to strictly 1 or 0
# then turns them into floats 1.0 or 0.0 for the weight updating to work 
# then reshapes the array into a 784-bit long string
def prepare_images(images):
    return (images > 127).astype(np.float32).reshape(-1, 784)


def main():
    from tensorflow.keras.datasets import mnist
    # imports the sets of training and testing images from mnist
    (train_images, train_labels), (test_images, test_labels) = mnist.load_data()
    train_images = prepare_images(train_images)
    test_images = prepare_images(test_images)

    # all the weights nad biases start out as random numbers
    rng = np.random.default_rng(42)
    W = rng.normal(0, 0.01, size=(10, 784)).astype(np.float32)
    b = np.zeros(10, dtype=np.float32)
    # learning rate is kind of arbitrary but we settled on a conventional 0.01
    learning_rate = 0.01
    # it runs through the training set of images 5 times, and each pass is called an epoch
    epochs = 5

    for epoch in range(epochs):
        # each epoch is one pass through the training set, but shuffled 
        for i in rng.permutation(len(train_images)):
            # calls the helper 
            train_one(train_images[i], int(train_labels[i]), W, b, learning_rate)
        print(f"Finished epoch {epoch + 1}/{epochs}")

    # test on images that weren't used for weight updates
    predictions = np.array([predict(x, W, b) for x in test_images])
    accuracy = np.mean(predictions == test_labels)
    print(f"Test accuracy: {accuracy:.1%}")

    # these learned numbers are what get transferred to the FPGA
    np.savez("digit_model.npz", W=W, b=b)
    print("Saved weights and biases to digit_model.npz")
    
if __name__ == "__main__":
    main()
