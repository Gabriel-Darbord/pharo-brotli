# Reading

`Brotli class>>decompress:` takes a `ByteArray` with all the data, and answers a `ByteArray`. The data must end where the byte array ends.

## Data from strangers

A few bytes of Brotli can become gigabytes. This is no mistake in the data, so only you can say how much is too much:

```smalltalk
Brotli decompress: bytes maximumSize: 1000000.
```

A larger result signals a `BrotliLimitError`. This happens at the start of the block that goes over the limit, so before the memory is used.

Without a limit, memory grows with the bytes that are really there. Data that only says that it is large gets no memory.

## Errors

| Class | Meaning |
| --- | --- |
| `BrotliError` | The data is wrong. |
| `BrotliTruncatedError` | The data ends too early. What came before has no mistake. |
| `BrotliLimitError` | The result is larger than you allowed. |

The last two are subclasses of the first one, so one handler is enough. `position` is the byte where the reader was when it saw the mistake. The byte that was damaged can be an earlier one.

A stream cannot go on after an error. Each later read signals the same error again, and gives no more bytes. An error of the other stream also stops the reader: each later read then signals a `BrotliError`. This is also true for a read in the handler of that error, and after a time limit that stopped a read in the middle.

Brotli has no checksum. Changed data can be correct Brotli for other bytes, and then no reader can see it. If this matters, send a checksum beside the data.

## Streams

`BrotliReadStream` reads from another binary stream, and is a stream itself:

```smalltalk
'log.br' asFileReference binaryReadStreamDo: [ :file |
	| stream |
	stream := BrotliReadStream on: file.
	stream maximumSize: 100000000.
	[ stream atEnd ] whileFalse: [ self handle: (stream next: 65536) ] ].
```

It keeps the window that the writer chose, and some more. A normal window has at most 16 MB. So the memory stays flat, however long the file is.

It takes bytes from the other stream in pieces of 64 KB. Two cases need `on:pieceSize:` with a piece size of 1. It is slower, but it takes no byte too early:

- **Something comes after the Brotli data** in the same stream.
- **The other side writes a part, flushes, and waits** for you. `readSomeInto:startingAt:count:` then gives what is there, and waits only for the first byte.

`checkNothingFollows` signals an error if there are more bytes after the end. `Brotli class>>decompress:` does this by itself.
