"""Make many different inputs, always the same ones for the same seed.

Usage: python inputs.py COUNT SEED OUTPUT [TEXT_FILE ...]

Pieces of the text files, if there are any, are used beside the made-up text.
"""

import random
import string
import sys

import records

LETTERS = string.ascii_lowercase
TAGS = ["div", "span", "a", "p", "li", "ul", "td", "script", "meta", "h1"]
OTHER_SCRIPTS = "àéîõüßñçøåжзиклмнαβγδεשלוםعربي日本語中文字한국어"


def size(rng, largest=200_000):
    """Small sizes are the most frequent, but each order of magnitude has some."""
    return int(2 ** rng.uniform(0, largest.bit_length() - 1)) + rng.randrange(3)


def words(rng, count):
    return ["".join(rng.choices(LETTERS, k=rng.randint(1, 12))) for _ in range(count)]


def cut(make, rng, wanted):
    parts, length = [], 0
    while length < wanted:
        part = make()
        parts.append(part)
        length += len(part)
    return b"".join(parts)[:wanted]


def made_up_text(rng, wanted, texts):
    vocabulary = words(rng, rng.choice([5, 50, 500, 5000]))
    return cut(lambda: (rng.choice(vocabulary) + rng.choice([" ", " ", " ", ", ", ". ", "\n"])).encode(), rng, wanted)


def real_text(rng, wanted, texts):
    if not texts:
        return made_up_text(rng, wanted, texts)
    text = rng.choice(texts)
    start = rng.randrange(max(1, len(text) - wanted))
    return text[start:start + wanted]


def html(rng, wanted, texts):
    names = words(rng, 20)

    def element():
        tag = rng.choice(TAGS)
        return f'<{tag} class="{rng.choice(names)}" id="{rng.randrange(1000)}">{rng.choice(names)}</{tag}>\n'.encode()

    return cut(element, rng, wanted)


def unicode_text(rng, wanted, texts):
    return cut(lambda: ("".join(rng.choices(OTHER_SCRIPTS, k=rng.randint(1, 9))) + " ").encode(), rng, wanted)


def random_bytes(rng, wanted, texts):
    return rng.randbytes(wanted)


def few_values(rng, wanted, texts):
    values = rng.randbytes(rng.randint(1, 20))
    return bytes(rng.choices(values, k=wanted))


def runs(rng, wanted, texts):
    return cut(lambda: rng.randbytes(1) * size(rng, 5000), rng, wanted)


def repeated(rng, wanted, texts):
    piece = rng.randbytes(size(rng, 40_000))
    return (piece * (wanted // len(piece) + 1))[:wanted]


def rows(rng, wanted, texts):
    """Numbers in columns, as in a picture, a sound or a table of a database."""
    width = rng.randint(2, 40)
    row = bytearray(rng.randbytes(width))

    def next_row():
        for _ in range(rng.randint(0, 3)):
            place = rng.randrange(width)
            row[place] = (row[place] + rng.randint(-2, 2)) % 256
        return bytes(row)

    return cut(next_row, rng, wanted)


def far_copies(rng, wanted, texts):
    """Pieces from far behind, between bytes that do not repeat."""
    result = bytearray(rng.randbytes(min(wanted, 50)))
    while len(result) < wanted:
        if rng.random() < 0.5:
            result += rng.randbytes(rng.randint(1, 200))
        else:
            start = rng.randrange(len(result))
            result += result[start:start + rng.randint(2, 300)]
    return bytes(result[:wanted])


KINDS = [made_up_text, real_text, html, unicode_text, random_bytes, few_values, runs, repeated, rows, far_copies]


def mixed(rng, wanted, texts):
    parts = rng.randint(2, 6)
    return b"".join(rng.choice(KINDS)(rng, wanted // parts + 1, texts) for _ in range(parts))[:wanted]


def make(number, rng, texts):
    if number % 100 == 0:
        return b""
    if number % 100 == 1:
        return rng.randbytes(1)
    if number % 4000 == 2:  # larger than the largest window
        return mixed(rng, (1 << 24) + rng.randrange(1 << 20), texts)
    kind = rng.choice(KINDS + [mixed, mixed])
    return kind(rng, size(rng), texts)


def main(count, seed, output, *names):
    texts = []
    for name in names:
        with open(name, "rb") as file:
            texts.append(file.read())
    rng = random.Random(int(seed))
    records.write(output, (make(number, rng, texts) for number in range(int(count))))


if __name__ == "__main__":
    main(*sys.argv[1:])
