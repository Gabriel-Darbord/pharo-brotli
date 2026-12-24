"""Compare with the reference implementation, the Python module `brotli`.

python reference.py pack ORIGINALS PACKED
    Write each original with one quality from 0 to 11 and one window from 10 to 24, all of them in turn.

python reference.py unpack PACKED ORIGINALS
    Read each packed record, and tell if it is the original.

python reference.py damage PACKED COUNT SEED DAMAGED VERDICTS
    Change, remove or add bytes in COUNT records. A verdict is empty if the
    reference refuses the data, and else it is "1" and the bytes that it read.
"""

import random
import sys

import brotli

import records

MODES = [brotli.MODE_GENERIC, brotli.MODE_TEXT, brotli.MODE_FONT]
LARGEST_RESULT = 1 << 26


def pack(originals, packed):
    def items():
        for number, original in enumerate(records.read(originals)):
            yield brotli.compress(
                original,
                mode=MODES[number // 180 % 3],
                quality=number % 12,
                lgwin=10 + number // 12 % 15,
            )

    records.write(packed, items())


def unpack(packed, originals):
    count = wrong = size = packed_size = 0
    for data, original in zip(records.read(packed), records.read(originals), strict=True):
        try:
            right = brotli.decompress(data) == original
        except brotli.error:
            right = False
        if not right:
            wrong += 1
            print(f"record {count} is wrong")
        count += 1
        size += len(original)
        packed_size += len(data)
    print(f"{count} records, {wrong} wrong, {size} bytes, {packed_size} packed")
    return wrong


def judge(data):
    """The bytes, or None if the data is wrong. Nothing here grows without limit."""
    reader = brotli.Decompressor()
    result = bytearray()
    try:
        result += reader.process(data, output_buffer_limit=LARGEST_RESULT)
        while not reader.can_accept_more_data() and len(result) < LARGEST_RESULT:
            result += reader.process(b"", output_buffer_limit=LARGEST_RESULT - len(result))
    except brotli.error:
        return None
    if len(result) >= LARGEST_RESULT:
        raise OverflowError("a result is larger than this check expects")
    if not reader.is_finished():
        return None
    try:
        return brotli.decompress(data)  # refuses bytes after the end
    except brotli.error:
        return None


def damaged(data, rng):
    data = bytearray(data)
    for _ in range(rng.choice([1, 1, 1, 2, 5])):
        place = rng.randrange(min(len(data), rng.choice([20, 200, len(data)])) or 1) if data else 0
        kind = rng.randrange(5)
        if kind == 0 and data:
            data[place] ^= 1 << rng.randrange(8)
        elif kind == 1 and data:
            data[place] = rng.randrange(256)
        elif kind == 2:
            del data[place:place + rng.randint(1, 4)]
        elif kind == 3:
            data[place:place] = rng.randbytes(rng.randint(1, 4))
        else:
            del data[place:]
    return bytes(data)


def damage(packed, count, seed, damaged_name, verdicts):
    rng = random.Random(int(seed))
    sources = [data for data in records.read(packed) if len(data) < 50_000]
    results, refused = [], 0
    items = [damaged(sources[number % len(sources)], rng) for number in range(int(count))]
    records.write(damaged_name, items)

    def judged():
        nonlocal refused
        for item in items:
            result = judge(item)
            refused += result is None
            yield b"" if result is None else b"1" + result

    records.write(verdicts, judged())
    print(f"{len(items)} records, the reference refuses {refused}")


if __name__ == "__main__":
    sys.exit(globals()[sys.argv[1]](*sys.argv[2:]))
