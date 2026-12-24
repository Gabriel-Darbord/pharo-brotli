# Which format to choose

Often another format is the better choice.

| Format | In Pharo | Choose it when |
| --- | --- | --- |
| Brotli | This library, in pure Pharo | You send text to browsers, or must read a file that is in Brotli. You want small files without a library in C. |
| gzip | `GZipReadStream` and `GZipWriteStream`, in each image | Every program must read it, also old ones. You want no package to load. |
| LZ4 | [pharo-lz4-tools](https://github.com/svenvc/pharo-lz4-tools), in Pharo | Speed matters more than size, such as for data that stays on one machine or in one network. |
| Zstandard | [pharo-zstd](https://github.com/Gabriel-Darbord/pharo-zstd), a binding to the library in C | You have much data, and you control both sides. It is fast and small, but the library in C must be there. |

Some hints:

- **For the web**, use Brotli for browsers, and keep gzip for the others. Browsers ask for Brotli only over HTTPS.
- **For very small texts**, the built-in dictionary of Brotli helps, because it holds words of web pages and of several languages. A [dictionary of your own](dictionaries.md) helps more.
- **For logs and backups** of many gigabytes, use Zstandard. The library in C is many times faster than anything in pure Pharo.
- **For pictures, films and archives**, use nothing. They are packed already.
- **If you must notice damaged data**, gzip has a checksum and Zstandard can have one. Brotli has none.

[Measurements](measurements.md) compares the sizes and the times with those of gzip in Pharo.
