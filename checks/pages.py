"""Get web pages from Common Crawl, to compare sizes on them.

python -I pages.py COUNT OUTPUT

The pages are the first COUNT answers with HTML in UTF-8, from 2,000 to 2,000,000 bytes, of one file
of the crawl CC-MAIN-2024-10 (https://commoncrawl.org). The file does not change, so everyone gets the
same pages. They belong to their authors: this repository does not hold them.
"""

import re
import struct
import sys
import urllib.request
import zlib

ADDRESS = (
    "https://data.commoncrawl.org/crawl-data/CC-MAIN-2024-10/segments/1707947473347.0/warc/"
    "CC-MAIN-20240220211055-20240221001055-00000.warc.gz"
)
FIRST_BYTES = 40_000_000


def members(data):
    """Each record of the crawl is one member of the gzip file."""
    while data:
        reader = zlib.decompressobj(31)
        try:
            record = reader.decompress(data)
        except zlib.error:
            return
        if not reader.eof:
            return
        yield record
        data = reader.unused_data


def page(record):
    """The body of an answer with HTML, or None."""
    parts = record.split(b"\r\n\r\n", 2)
    if len(parts) < 3 or b"WARC-Type: response" not in parts[0]:
        return None
    if not re.search(rb"(?im)^content-type: *text/html; *charset=utf-8", parts[1]):
        return None
    body = parts[2].removesuffix(b"\r\n\r\n")
    return body if 2_000 <= len(body) <= 2_000_000 else None


def main(count, output):
    request = urllib.request.Request(ADDRESS, headers={"Range": f"bytes=0-{FIRST_BYTES - 1}"})
    with urllib.request.urlopen(request, timeout=300) as answer:
        data = answer.read(FIRST_BYTES)
    pages = [body for record in members(data) if (body := page(record))][: int(count)]
    if len(pages) < int(count):
        sys.exit(f"only {len(pages)} pages in the first {FIRST_BYTES} bytes")
    with open(output, "wb") as file:
        for body in pages:
            file.write(struct.pack("<I", len(body)) + body)
    print(f"{len(pages)} pages, {sum(map(len, pages))} bytes, checksum {zlib.crc32(b''.join(pages)):08x}")


if __name__ == "__main__":
    main(*sys.argv[1:])
