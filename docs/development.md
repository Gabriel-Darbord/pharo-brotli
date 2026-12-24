# Development

## Packages

| Package | What is in it |
| --- | --- |
| `Brotli` | The format: reading, writing, dictionaries. It needs only the kernel of Pharo. |
| `Brotli-Zinc` | The plug for a client, and the delegate for a server. |
| `Brotli-Inspector` | The report on a file, and its panes. |
| `Brotli-Tests`, `Brotli-Zinc-Tests`, `Brotli-Inspector-Tests` | The tests. |
| `Brotli-Checks` | Classes that compare Pharo with other programs, and that measure. |

The group `default` of the baseline has the first three, `tests` has the tests, and `all` has everything.

Start with the comments of `BrotliDecoder` and `BrotliEncoder`. Each comment has an example, and a test runs those of the package `Brotli`.

The built-in dictionary is in `BrotliWordList`, as text in the source. It is unpacked at the first use, and the image keeps only one copy.

## Checks against the reference

The tests hold small files of the reference implementation. The folder `checks` compares much more, in both directions, with version 1.2.1 of [google/brotli](https://github.com/google/brotli). CI does this on Linux for each pull request, with fewer inputs.

You need Python, a C compiler, Git, and an image with the group `all`:

```bash
checks/build-reference.sh ../reference
python3 -m venv ../python
../python/bin/pip install --requirement checks/requirements.txt
PYTHON=../python/bin/python checks/run.sh "$VM" "$IMAGE" ../reference 20000
```

`run.sh` checks that

- each compressed file in the folder `tests/testdata` of the reference gives its original,
- Pharo reads what the reference writes, with every quality and every window, at once and in pieces,
- Pharo and the reference agree on damaged data: both refuse it, or both read the same bytes,
- a stream that found an error signals it again at each later read,
- the Python module and the command `brotli` read what Pharo writes at each level,
- the same is true with dictionaries of the user and with large windows.

The inputs are random, but the same ones each time. They are of many kinds: text, repeats, random bytes, no byte, one byte, and more bytes than the window.

`checks/http.sh "$VM" "$IMAGE"` checks Zinc against [Node](https://nodejs.org) and `curl`, as client and as server.

[Measurements](measurements.md) says how the sizes and times are made.

## Critiques

Some critiques of Pharo stay on purpose:

- **Long methods, high complexity, many arguments and many variables** in the reader and in the search for repeats. These run for each byte, and a message for each step makes them much slower.
- **`perform:`** in the reader, because the name of its next step is data. It can stop after any step and go on later.
- **`at: 1`** where an index is a place in a table, not "the first one".
- **String concatenation** in tests and checks, where speed does not matter.
