# Writing

`Brotli class>>compress:` uses level 3. `compress:level:` takes another one.

| Level | How it works | For |
| --- | --- | --- |
| 1 | One look for each place, and one code for each kind of symbols. | Data that is sent once, and quickly. |
| 2 | The best of some earlier places. | Pages that a server makes for each request. |
| 3 | The best of more places and of the words of the built-in dictionary. Several blocks, and codes that depend on the bytes before. | Most data. |
| 4 | The cheapest of all ways to write the data. | Files that are written once and read often. |

Reading takes about the same time for all of them. [Measurements](measurements.md) has the sizes and the times.

Data that does not get smaller, such as a picture, is stored as it is, with a few bytes more.

## Streams

```smalltalk
'log.br' asFileReference binaryWriteStreamDo: [ :file |
	| stream |
	stream := BrotliWriteStream on: file level: 2.
	stream nextPutAll: 'first line' utf8Encoded.
	stream finish ].
```

`finish` writes the end of the data. Without it, a reader says that the data ends too early. `close` does the same, and closes the other stream too. Nothing can be written after the end: more bytes signal an error.

`flush` sends everything that was written so far, and the reader can give it at once. Use it when somebody waits. Each `flush` costs a few bytes, and the data is packed less well.

## The encoder

`BrotliEncoder` has the options that are used less often. Give it to a stream with `BrotliWriteStream class>>on:encoder:`.

- `windowWidth:` is a number from 10 to 24. A copy can go back by 2 to this power, less 16 bytes. The reader needs so much memory. A small window is for readers with little memory.
- `dictionary:` and `allowsLargeWindow:` are in [Dictionaries and large windows](dictionaries.md).
