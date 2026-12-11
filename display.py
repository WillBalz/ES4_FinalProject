from pathlib import Path
from random import Random

SLOTS_PER_QUESTION = 16
SHUFFLE = True
SEED = 42

# Expression, answer
EASY = [
    ("2+3", 5), ("7-4", 3), ("1+8", 9),
    ("6-6", 0), ("3+4", 7), ("9-5", 4),
    ("2+0", 2), ("8-2", 6), ("4+4", 8),
    ("5-4", 1), ("1+2", 3), ("7-2", 5),
    ("0+6", 6), ("9-2", 7), ("2+2", 4),
]

MEDIUM = [
    ("(2+3)*2-4", 6),
    ("3*(5-3)+1", 7),
    ("12/(2+2)+5", 8),
    ("(9-3)/2+1", 4),
    ("2*(4+1)-1", 9),
    ("(7+5)/3-2", 2),
    ("4*2-(3+5)", 0),
    ("(8-2)/3+1", 3),
    ("6+2*3-7", 5),
    ("(10-4)/2-2", 1),
    ("(3+3)*2-4", 8),
    ("15/(2+3)+4", 7),
    ("2*(6-2)-5", 3),
    ("(9+3)/4+3", 6),
    ("5*2-(6+2)", 2),
    ("(8+4)/3+5", 9),
    ("3*(4-1)-4", 5),
    ("(7-3)*2-4", 4),
    ("18/(4+2)-2", 1),
    ("(5+3)/2-4", 0),
]

# Lower bound, upper bound, integrand, answer
HARD = [
    ("0", "1", "0", 0),
    ("0", "1", "1", 1),
    ("0", "2", "1", 2),
    ("0", "3", "1", 3),
    ("0", "2", "2", 4),
    ("0", "1", "5", 5),
    ("0", "3", "2", 6),
    ("0", "1", "7", 7),
    ("0", "4", "2", 8),
    ("0", "3", "3", 9),
    ("0", "2", "x", 2),
    ("0", "2", "2x", 4),
    ("0", "1", "6x", 3),
    ("0", "1", "3x^2", 1),
    ("0", "2", "3x^2", 8),
]


def arithmetic_glyphs(expression):
    # Each glyph is (character, x offset, y offset, small).
    return [(char, column * 16, 8, False)
            for column, char in enumerate(expression)]


def integral_glyphs(lower, upper, integrand):
    glyphs = [
        ("|", 0, 8, False),
        (upper, 16, 0, True),
        (lower, 16, 24, True),
    ]

    base, _, exponent = integrand.partition("^")

    x = 32
    for char in base:
        glyphs.append((char, x, 8, False))
        x += 16

    if exponent:
        glyphs.append((exponent, x, 0, True))
        x += 8

    glyphs.append(("d", x + 4, 8, False))
    glyphs.append(("x", x + 20, 8, False))
    return glyphs


def pack_glyph(char, x, y, small):
    # [20:13] x, [12:8] y, [7] small, [6:0] character code
    if not (0 <= x < 256 and 0 <= y < 32):
        raise ValueError(f"Glyph position out of range: {(x, y)}")

    return (x << 13) | (y << 8) | (int(small) << 7) | ord(char)


def write_mem(filename, values, hex_digits):
    data = "".join(f"{value:0{hex_digits}x}\n" for value in values)
    Path(filename).write_bytes(data.encode("ascii"))
    print(f"{filename} — {len(values):,} entries, {len(data):,} bytes")


def main():
    questions = [
        (arithmetic_glyphs(expression), answer, 0)
        for expression, answer in EASY
    ]
    questions.extend(
        (arithmetic_glyphs(expression), answer, 1)
        for expression, answer in MEDIUM
    )
    questions.extend(
        (integral_glyphs(lower, upper, integrand), answer, 2)
        for lower, upper, integrand, answer in HARD
    )

    if SHUFFLE:
        Random(SEED).shuffle(questions)

    glyph_words = []
    answers = []
    difficulties = []

    for glyphs, answer, difficulty in questions:
        if len(glyphs) > SLOTS_PER_QUESTION:
            raise ValueError("Question exceeds its glyph slots")
        if not 0 <= answer <= 9:
            raise ValueError(f"Answer out of range: {answer}")

        glyph_words.extend(pack_glyph(*glyph) for glyph in glyphs)
        glyph_words.extend([0] * (SLOTS_PER_QUESTION - len(glyphs)))
        answers.append(answer)
        difficulties.append(difficulty)

    write_mem("questions.mem", glyph_words, 6)
    write_mem("answers.mem", answers, 1)
    write_mem("difficulty.mem", difficulties, 1)


if __name__ == "__main__":
    main()