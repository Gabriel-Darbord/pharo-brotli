"""Compare dictionaries of the user and large windows with the reference library.

The Python module `brotli` knows neither, so this calls the C library. It must be
built with BROTLI_EXPERIMENTAL, because only then it reads dictionaries in the
format of RFC 9841. The variable BROTLI_LIBRARY has the path of the library.

python dictionaries.py make COUNT SEED DICTIONARIES ORIGINALS PACKED
    Make dictionaries and inputs that use them, and write each input.
    Before each dictionary is a byte: 1 for the format of RFC 9841, plus 2 for a large
    window, plus 4 if the library refuses the dictionary. An input is written without
    a dictionary then.

python dictionaries.py unpack DICTIONARIES PACKED ORIGINALS
    Read each packed record with its dictionary, and tell if it is the original.
"""

import ctypes
import os
import random
import struct
import sys

import records

SERIALIZED, LARGE, WRONG = 1, 2, 4
LETTERS = [letter.encode() for letter in "abcdefghijklmnopqrstuvwxyzéüñжд語"]

library = ctypes.CDLL(os.environ["BROTLI_LIBRARY"])


def function(name, result, *arguments):
    found = getattr(library, name)
    found.restype, found.argtypes = result, arguments
    return found


pointer, size_t, integer = ctypes.c_void_p, ctypes.c_size_t, ctypes.c_int
size_pointer, data_pointer = ctypes.POINTER(size_t), ctypes.POINTER(ctypes.c_char_p)
new_dictionary = function("BrotliSharedDictionaryCreateInstance", pointer, pointer, pointer, pointer)
attach = function("BrotliSharedDictionaryAttach", integer, pointer, integer, size_t, ctypes.c_char_p)
free_dictionary = function("BrotliSharedDictionaryDestroyInstance", None, pointer)
prepare = function("BrotliEncoderPrepareDictionary", pointer, integer, size_t, ctypes.c_char_p, integer, pointer, pointer, pointer)
free_prepared = function("BrotliEncoderDestroyPreparedDictionary", None, pointer)
new_encoder = function("BrotliEncoderCreateInstance", pointer, pointer, pointer, pointer)
set_encoder = function("BrotliEncoderSetParameter", integer, pointer, integer, ctypes.c_uint32)
attach_prepared = function("BrotliEncoderAttachPreparedDictionary", integer, pointer, pointer)
encode = function("BrotliEncoderCompressStream", integer, pointer, integer, size_pointer, data_pointer, size_pointer, ctypes.POINTER(pointer), size_pointer)
free_encoder = function("BrotliEncoderDestroyInstance", None, pointer)
new_decoder = function("BrotliDecoderCreateInstance", pointer, pointer, pointer, pointer)
set_decoder = function("BrotliDecoderSetParameter", integer, pointer, integer, ctypes.c_uint32)
attach_decoder = function("BrotliDecoderAttachDictionary", integer, pointer, integer, size_t, ctypes.c_char_p)
decode = function("BrotliDecoderDecompressStream", integer, pointer, size_pointer, data_pointer, size_pointer, ctypes.POINTER(pointer), size_pointer)
free_decoder = function("BrotliDecoderDestroyInstance", None, pointer)


def is_right(dictionary):
    instance = new_dictionary(None, None, None)
    result = attach(instance, dictionary[0] & SERIALIZED, len(dictionary) - 1, dictionary[1:])
    free_dictionary(instance)
    return bool(result)


def pack(data, dictionary, quality, width):
    kind, content = dictionary[0], dictionary[1:]
    encoder = new_encoder(None, None, None)
    set_encoder(encoder, 1, quality)
    set_encoder(encoder, 6, bool(kind & LARGE))
    set_encoder(encoder, 2, width)
    prepared = prepare(kind & SERIALIZED, len(content), content, quality, None, None, None)
    if not prepared or not attach_prepared(encoder, prepared):
        raise ValueError("the library refuses to write with this dictionary")
    output = ctypes.create_string_buffer(2 * len(data) + 1000)
    left, source = size_t(len(data)), ctypes.c_char_p(data)
    room, target = size_t(len(output)), pointer(ctypes.addressof(output))
    if not encode(encoder, 2, left, source, room, target, None) or left.value:
        raise ValueError("the library cannot write this")
    free_encoder(encoder)
    free_prepared(prepared)
    return output.raw[: len(output) - room.value]


def read(packed, dictionary, size):
    """The original, or None if the data is wrong or has another size."""
    kind, content = dictionary[0], dictionary[1:]
    decoder = new_decoder(None, None, None)
    set_decoder(decoder, 1, bool(kind & LARGE))
    if not attach_decoder(decoder, kind & SERIALIZED, len(content), content):
        return None
    output = ctypes.create_string_buffer(size + 1)
    left, source = size_t(len(packed)), ctypes.c_char_p(packed)
    room, target = size_t(len(output)), pointer(ctypes.addressof(output))
    result = decode(decoder, left, source, room, target, None)
    free_decoder(decoder)
    if result != 1 or left.value or room.value != 1:
        return None
    return output.raw[:size]


def word(rng, size):
    """Exactly so many bytes. A letter can be cut."""
    result = b""
    while len(result) < size:
        result += rng.choice(LETTERS[:26] if rng.random() < 0.9 else LETTERS)
    return result[:size]


def text(rng, words, size):
    result = b""
    while len(result) < size:
        part = rng.choice(words)
        change = rng.randrange(8)
        if change == 0:
            part = part[:1].upper() + part[1:]
        elif change == 1:
            part = part.upper()
        elif change == 2:
            part = part[: -rng.randint(1, 4)]
        elif change == 3:
            part = part[rng.randint(1, 4):]
        result += part + rng.choice([b" ", b" ", b", ", b"", b"\n", b" the "])
    return result[:size]


def prefix_size(size):
    result = b""
    while size > 127:
        result += bytes([size & 127 | 128])
        size >>= 7
    return result + bytes([size])


def word_list(rng, all_words):
    widths = [rng.choice([0, 0, 0, 1, 2, 3, 5]) for _ in range(28)]
    result = bytes(widths)
    for index, width in enumerate(widths):
        for _ in range(1 << width if width else 0):
            new = word(rng, index + 4)
            all_words.append(new)
            result += new
    return result


def transform_list(rng):
    affixes = [word(rng, rng.randint(1, 5)) for _ in range(rng.randint(0, 6))] + [b" ", b", ", b" the "]
    table = b"".join(bytes([len(affix)]) + affix for affix in affixes) + b"\0"
    count = rng.choice([1, 3, 10, 40, 255])
    rows = [[rng.randint(0, len(affixes)), rng.randrange(23), rng.randint(0, len(affixes))] for _ in range(count)]
    rows[0] = [len(affixes), 0, len(affixes)]
    result = struct.pack("<H", len(table)) + table + bytes([count]) + bytes(sum(rows, []))
    if any(row[1] > 20 for row in rows):
        for row in rows:
            result += struct.pack("<H", rng.choice([rng.randrange(65536), 1, 32, 65504]) if row[1] > 20 else 0)
    return result


def serialized(rng, prefix, all_words):
    word_lists = [word_list(rng, all_words) for _ in range(rng.randint(0, 3))]
    transform_lists = [transform_list(rng) for _ in range(rng.randint(0, 3))]
    result = b"\x91\0" + prefix_size(len(prefix)) + prefix
    result += bytes([len(word_lists)]) + b"".join(word_lists)
    result += bytes([len(transform_lists)]) + b"".join(transform_lists)
    if word_lists or transform_lists:
        count = rng.choice([1, 1, 2, 5, 64])
        result += bytes([count])
        for _ in range(count):
            result += bytes([rng.randint(0, len(word_lists)), rng.randint(0, len(transform_lists))])
        if rng.random() < 0.4:
            result += b"\1" + bytes(rng.randrange(count) for _ in range(64))
        else:
            result += b"\0"
    return result


def damaged(rng, dictionary):
    data = bytearray(dictionary)
    if rng.random() < 0.5:
        del data[rng.randrange(1, len(data)):]
    else:
        data[rng.randrange(1, min(len(data), 400))] = rng.choice([0, 1, 65, 255])
    return bytes(data)


def usable(dictionary):
    return dictionary if not dictionary[0] & WRONG else bytes([dictionary[0] & LARGE])


def make(count, seed, dictionaries_name, originals_name, packed_name):
    rng = random.Random(int(seed))
    dictionaries, originals, packed = [], [], []
    for number in range(int(count)):
        words = [word(rng, rng.randint(4, 12)) for _ in range(200)] + [b"time", b"government", b"international"]
        prefix = text(rng, words, rng.choice([0, 1, 3, 50, 1000, 70000]))
        kind = rng.randrange(4)
        content = serialized(rng, prefix, words) if kind & SERIALIZED else prefix
        dictionary = bytes([kind]) + content
        if kind & SERIALIZED and rng.random() < 0.3:
            dictionary = damaged(rng, dictionary)
        data = text(rng, words, rng.choice([0, 1, 20, 200, 3000, 100000]))
        if prefix and rng.random() < 0.7:
            place = rng.randrange(len(prefix))
            data = prefix[place: place + rng.choice([5, 100, 5000])] + data + prefix[-rng.randint(1, 300):]
        if not is_right(dictionary):
            dictionary = bytes([kind | WRONG]) + dictionary[1:]
        width = rng.randint(10, 30 if kind & LARGE else 24)
        dictionaries.append(dictionary)
        # With a few dictionaries, version 1.2.1 writes a word that the dictionary does not have at that
        # place. If its own reader gives other bytes of the same size, Pharo must give them too. If it
        # refuses the data, the next quality writes it.
        original = None
        for quality in range(number % 12, number % 12 + 12):
            result = pack(data, usable(dictionary), quality % 12, width)
            original = read(result, usable(dictionary), len(data))
            if original == data:
                break
            print(f"record {number}: the library does not read what it wrote with quality {quality % 12}")
            if original is not None:
                break
        originals.append(original)
        packed.append(result)
    records.write(dictionaries_name, dictionaries)
    records.write(originals_name, originals)
    records.write(packed_name, packed)
    print(f"{count} records, the reference refuses {sum(each[0] & WRONG > 0 for each in dictionaries)} dictionaries")


def unpack(dictionaries, packed, originals):
    count = wrong = size = 0
    for dictionary, data, original in zip(records.read(dictionaries), records.read(packed), records.read(originals), strict=True):
        if read(data, usable(dictionary), len(original)) != original:
            wrong += 1
            print(f"record {count} is wrong")
        count += 1
        size += len(data)
    print(f"{count} records, {wrong} wrong, {size} packed")
    return wrong


if __name__ == "__main__":
    sys.exit(globals()[sys.argv[1]](*sys.argv[2:]))
