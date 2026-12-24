"""Many byte strings in one file: four bytes for the size, lowest first, and then the bytes."""

import struct


def write(name, items):
    with open(name, "wb") as file:
        for item in items:
            file.write(struct.pack("<I", len(item)))
            file.write(item)


def read(name):
    with open(name, "rb") as file:
        while header := file.read(4):
            size = struct.unpack("<I", header)[0]
            item = file.read(size)
            if len(item) != size:
                raise EOFError(f"{name} ends in the middle of a record")
            yield item
