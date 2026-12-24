"""Read packed records with the command `brotli`, and tell if they are the originals.

python command.py BROTLI PACKED ORIGINALS

The command gets many files at once, because a new process for each record would take too long.
"""

import itertools
import pathlib
import subprocess
import sys
import tempfile

import records


def main(command, packed, originals):
    pairs = zip(records.read(packed), records.read(originals), strict=True)
    count = wrong = 0
    while batch := list(itertools.islice(pairs, 200)):
        with tempfile.TemporaryDirectory() as directory:
            folder = pathlib.Path(directory)
            for number, (data, _) in enumerate(batch):
                (folder / f"{number}.br").write_bytes(data)
            names = [f"{number}.br" for number in range(len(batch))]
            result = subprocess.run([command, "-d", *names], cwd=folder, capture_output=True, text=True)
            for number, (_, original) in enumerate(batch):
                output = folder / str(number)
                if not output.exists() or output.read_bytes() != original:
                    wrong += 1
                    print(f"record {count + number} is wrong {result.stderr[:200]}")
        count += len(batch)
    print(f"{count} records, {wrong} wrong")
    return wrong


if __name__ == "__main__":
    sys.exit(main(*sys.argv[1:]))
