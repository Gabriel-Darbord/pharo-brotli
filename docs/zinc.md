# Brotli with Zinc

[Zinc](https://github.com/svenvc/zinc) is the HTTP library in each Pharo image. This library does not change it. It uses the places where Zinc lets you put your own objects, so you can remove it again.

## A client

```smalltalk
client := ZnClient new.
plug := BrotliClientPlug insertInto: client.
client get: 'https://pharo.org/'.
plug remove.
```

The client now sends `br` in `Accept-Encoding`, and opens an answer in Brotli. It still reads gzip, and answers that are not packed. `remove` gives the client the options that it had before.

| Message to the plug | `contents` of the client |
| --- | --- |
| none | A string or bytes, as always. |
| `beBinary` | Always bytes. |
| `beStreaming` | A stream of the opened bytes. They are read from the connection while you read the stream. |

The limit of Zinc for the size of an answer counts the opened bytes. So a small answer cannot fill the memory.

The client does not ask for Brotli when it could not read it: with `streaming: true`, with a reader of your own, or for a part of a file (`Range`).

## A server

```smalltalk
server := ZnServer startOn: 8080.
server delegate: (BrotliDelegate on: server delegate).
"To remove it:"
server delegate: server delegate delegate.
```

The delegate stands between the server and your own delegate. It sends an answer in Brotli if the request accepts `br`. It leaves the answer as it is when

- the body is small already, such as a picture or an archive,
- the body is shorter than `minimumSize:`,
- the answer has a `Content-Encoding`, is a part of a file, or says `Cache-Control: no-transform`.

It also writes `Vary: Accept-Encoding`, so that a cache does not give the answer to a client that cannot read it. An `ETag` becomes a weak one.

`level:` chooses the level. The default is 2, a lower one than for files, because somebody waits for the answer. For files that do not change, write them once at level 4, and send them with `Content-Encoding: br`.

An answer whose length is not known goes out in parts, while it is read. When your entity sends `flush` to its stream, the client can read what is there so far.

**Secrets.** Do not pack a page that holds a secret beside text that a stranger chooses, such as a token beside a search term. The size of the answer can then tell the secret, also over HTTPS. This is true for gzip too, and is known as the BREACH attack. Say `Cache-Control: no-transform` for such pages.

## What is not covered

- The body of a request in Brotli is not opened by the server, and the client does not write one.
- Several encodings one over the other, such as `Content-Encoding: gzip, br`, are not opened.
