"""Make a table of sizes in Markdown, for gzip and each level in Pharo, and for the reference.

python sizes.py make TESTDATA PAGES ORIGINALS
    Put the originals of the test files, and the records of pages.py, in one file.
    `BrotliBenchmark writeSizesOf: 'ORIGINALS' to: 'SIZES'` then measures them in Pharo.

python sizes.py table TESTDATA PAGES SIZES
    Test files smaller than 1000 bytes are one row together, and so are the pages.
"""

import pathlib
import re
import sys

import brotli

import records

SMALL = 1000
QUALITIES = [1, 5, 11]


def items(testdata, pages):
    """Pairs of a name of a row, and bytes."""
    folder = pathlib.Path(testdata)
    names = {re.split(r"\.compressed(?:\.\d+)?$", path.name)[0] for path in folder.iterdir()}
    for name in sorted(names):
        data = (folder / name).read_bytes()
        yield (name if len(data) >= SMALL else "small files"), data
    for page in records.read(pages):
        yield "web pages", page


def table(testdata, pages, sizes):
    rows = {}
    with open(sizes) as lines:
        for (name, data), line in zip(items(testdata, pages), lines, strict=True):
            row = rows.setdefault(name, [0] * (6 + len(QUALITIES)))
            packed = [len(brotli.compress(data, quality=quality)) for quality in QUALITIES]
            for index, value in enumerate([len(data), *map(int, line.split()), *packed]):
                row[index] += value
    titles = ["Data", "Bytes", "gzip", *(f"Level {level}" for level in range(1, 5))]
    titles += [f"C, {quality}" for quality in QUALITIES]
    print("| " + " | ".join(titles) + " |")
    print("| --- |" + " ---: |" * (len(titles) - 1))
    for name, row in rows.items():
        print(f"| {name} | " + " | ".join(map(str, row)) + " |")


if __name__ == "__main__":
    command, *arguments = sys.argv[1:]
    if command == "make":
        records.write(arguments[2], (data for _, data in items(*arguments[:2])))
    else:
        table(*arguments)
