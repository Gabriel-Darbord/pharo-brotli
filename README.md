# Brotli for Pharo

[![Pharo](https://img.shields.io/badge/Pharo-13--15-%23aac9ff.svg)](https://github.com/pharo-project/pharo)
[![CI](https://github.com/Gabriel-Darbord/pharo-brotli/actions/workflows/ci.yml/badge.svg?branch=main&event=push)](https://github.com/Gabriel-Darbord/pharo-brotli/actions/workflows/ci.yml?query=branch%3Amain+event%3Apush)

[Brotli](https://www.rfc-editor.org/rfc/rfc7932) is a compressed format, and web servers use it for text. This library reads and writes it in pure Pharo. The image alone does the work, without a library in C.

- **It reads everything in the format**, and refuses wrong data with the place of the mistake.
- **It writes at four levels**, from fast to small. On text, the best one makes smaller files than gzip.
- **It works with streams**, so a file can be larger than the memory.
- **It is made for data from strangers.** You can limit the size of the result. Wrong data gives an error, never an endless loop.
- **It plugs into Zinc**, for the client and for the server.

[It is checked](docs/development.md) against the [reference implementation](https://github.com/google/brotli) in C, in both directions.

## Load

```smalltalk
Metacello new
	baseline: 'Brotli';
	repository: 'github://Gabriel-Darbord/pharo-brotli:main/src';
	load.
```

This does not load the tests. The group `core` holds only the format, without Zinc and the inspector.

## Use

```smalltalk
page := String loremIpsum: 10000.
packed := Brotli compress: page utf8Encoded.
(Brotli decompress: packed) utf8Decoded = page. "true"
```

Choose a level from 1, the fastest, to 4, the smallest. For data that you did not write, say how large the result may be:

```smalltalk
packed := Brotli compress: page utf8Encoded level: 4.
Brotli decompress: packed maximumSize: 1000000.
```

Files and connections have streams:

```smalltalk
'log.br' asFileReference binaryWriteStreamDo: [ :file |
	(BrotliWriteStream on: file)
		nextPutAll: 'A long log' utf8Encoded;
		finish ].
'log.br' asFileReference binaryReadStreamDo: [ :file |
	(BrotliReadStream on: file) upToEnd utf8Decoded ]. "'A long log'"
```

A client of Zinc asks for Brotli after one line:

```smalltalk
client := ZnClient new.
BrotliClientPlug insertInto: client.
client get: 'https://pharo.org/'.
```

A server of Zinc sends it after one line too:

```smalltalk
server delegate: (BrotliDelegate on: server delegate).
```

Inspect a file whose name ends with `.br` to see [what is in it](docs/inspector.md).

## What it does not cover

- **It is slower than the library in C.** If speed is what you need most, read [when another format is the better choice](docs/choosing.md).
- **It has four levels, not twelve.** The highest quality of the C program still makes files that are a little smaller.
- **The framing format of RFC 9841** is not read. Dictionaries of that RFC are.
- **Requests with a body in Brotli** are not opened by the server in Zinc. Only answers are packed and opened.

## Documentation

- [Reading](docs/reading.md): streams, limits, errors.
- [Writing](docs/writing.md): the levels, streams, `flush`.
- [Dictionaries and large windows](docs/dictionaries.md): two extensions that both sides must agree on.
- [Brotli with Zinc](docs/zinc.md): the client, the server, and how to remove them.
- [The inspector](docs/inspector.md): the blocks of a file, and where its bytes go.
- [Which format to choose](docs/choosing.md): Brotli, gzip, LZ4 or Zstandard.
- [Measurements](docs/measurements.md): sizes and times, beside gzip and the C program.
- [Development](docs/development.md): the packages, the tests, and the checks against the reference.
- [Changelog](CHANGELOG.md).

## License

[MIT](LICENSE). The built-in dictionary, its transformations and the test files come from [google/brotli](https://github.com/google/brotli) 1.2.1, which is under the MIT license too. The classes that hold them have its notice.
