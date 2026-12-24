# Dictionaries and large windows

Both are extensions of RFC 7932. Both sides must agree on them before the first byte, because the data does not say everything that the reader needs. All other Brotli data needs nothing from this page.

## Dictionaries of the user

A dictionary holds bytes that both sides know already. It helps in two cases:

- **Many small texts that are alike**, such as records in JSON. Each one alone is too short to have repeats.
- **A new version of something** that the reader has in its old version. Only the changes cost much.

```smalltalk
dictionary := BrotliDictionary prefix: '{"name": "", "address": ""}' utf8Encoded.
packed := Brotli
	compress: '{"name": "Ada", "address": "London"}' utf8Encoded
	level: 3
	dictionary: dictionary.
(Brotli decompress: packed dictionary: dictionary) utf8Decoded.
```

`BrotliReadStream>>dictionary:` and `BrotliEncoder>>dictionary:` do the same for streams. Choose the dictionary before the first byte.

With the wrong dictionary there is an error or a wrong result, because the format has no checksum. The command `brotli` reads and writes the same data with its option `-D`.

`BrotliDictionary class>>serialized:` reads the dictionary format of [RFC 9841](https://www.rfc-editor.org/rfc/rfc9841), section 5. Such a dictionary can also have its own words and transformations. If it chooses its words by the bytes before them, the writer does not look for words, but the reader understands them.

The framing format of section 8 of that RFC, a file with several parts and checksums, is not read.

## Large windows

A normal window has at most 16 MB. So a repeat that is further away is not found. A large window has up to 1 GB:

```smalltalk
encoder := BrotliEncoder new
	allowsLargeWindow: true;
	windowWidth: 28;
	yourself.
stream := BrotliWriteStream on: file encoder: encoder.
```

A reader refuses such data unless it is allowed, because it can need a gigabyte of memory:

```smalltalk
(BrotliReadStream on: file) allowsLargeWindow: true; upToEnd.
```

Browsers do not read it. The command `brotli` does, with its option `--large_window`. Use this only for archives that you read yourself.
