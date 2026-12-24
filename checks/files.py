"""Put the compressed test files of google/brotli and their originals in two files of records.

python files.py TESTDATA PACKED ORIGINALS

`x.compressed` and `x.compressed.01` are two ways to write the file `x`. The files `compressed_file`
and `compressed_repeated` are originals, although their names say something else.
"""

import pathlib
import re
import sys

import records


def main(testdata, packed, originals):
    names = sorted(path for path in pathlib.Path(testdata).iterdir() if re.search(r"\.compressed(\.\d+)?$", path.name))
    records.write(packed, (path.read_bytes() for path in names))
    records.write(originals, (path.with_name(path.name.split(".compressed")[0]).read_bytes() for path in names))
    print(f"{len(names)} compressed files")


if __name__ == "__main__":
    main(*sys.argv[1:])
