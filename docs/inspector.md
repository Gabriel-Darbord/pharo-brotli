# The inspector

Inspect a file whose name ends with `.br`, and choose the pane "Brotli". Or make a report yourself:

```smalltalk
(BrotliReport onBytes: (Brotli compress: page utf8Encoded)) inspect.
(BrotliReport onFile: 'page.html.br' asFileReference) inspect.
```

![Two tables: where the bytes of the file go, and where the bytes of the original come from](inspector.png)

The pane "Bytes" answers two questions:

- **Where the bytes go**: how much of the file is for literals, commands, distances and codes.
- **Where the original comes from**: single bytes, copies from before, or words of the built-in dictionary.

The pane "Blocks" has a row for each block, with its place, its sizes, and how many codes it has.

This helps to see why a file is large. Many bytes for literals mean that few repeats were found. Many bytes for codes mean that the blocks are too small, often because of `flush`.

`shares`, `sources` and `blocks` give the same numbers to your own code. If the data is wrong, the report has the blocks before the mistake, and `error` says what is wrong. The inspector shows files up to 16 MB, and a report stops after 256 MB of output.
