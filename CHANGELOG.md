# Changelog

## Unreleased

The first version. It is checked against version 1.2.1 of the reference implementation.

### Added

- **Reading** of the whole format of RFC 7932, with `Brotli class>>decompress:`. Wrong data is a `BrotliError` that tells the place.
- **Reading from a stream** with `BrotliReadStream`, in pieces of any size. `maximumSize:` limits the result.
- **Writing at four levels**, with `Brotli class>>compress:level:`.
- **Writing to a stream** with `BrotliWriteStream`. `flush` sends what is there, so that the other side can read it.
- **Dictionaries of the user** (RFC 9841) for both directions, with `BrotliDictionary`.
- **Large windows**, for both directions, when you ask for them.
- **Zinc**: `BrotliClientPlug` for the client, and `BrotliDelegate` for the server.
- **The inspector** shows the blocks of a `.br` file, and where its bytes go.
