# Measurements

These numbers belong to one version and one machine. Make them again before you decide something with them. The last section tells how.

## Sizes

Sizes in bytes. "gzip" is `GZipWriteStream` in Pharo. "C" is version 1.2.1 of [google/brotli](https://github.com/google/brotli) with three of its qualities.

- The files are the originals of the folder `tests/testdata` of google/brotli. "small files" are those with less than 1000 bytes, together.
- "web pages" are 100 pages of [Common Crawl](https://commoncrawl.org), each packed alone. They are the first ones in HTML and UTF-8 of one file of the crawl CC-MAIN-2024-10.

| Data | Bytes | gzip | Level 1 | Level 2 | Level 3 | Level 4 | C, 1 | C, 5 | C, 11 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| small files | 1801 | 1197 | 1123 | 1109 | 948 | 913 | 1217 | 1060 | 933 |
| alice29.txt | 152089 | 54826 | 64064 | 54254 | 49930 | 46642 | 60292 | 52809 | 46487 |
| asyoulik.txt | 125179 | 49135 | 55505 | 48646 | 45247 | 42851 | 53394 | 47583 | 42712 |
| backward65536 | 65792 | 260 | 25 | 19 | 19 | 19 | 31 | 19 | 20 |
| bb.binast | 12356697 | 5631405 | 6612084 | 6214080 | 3917617 | 3518288 | 6300528 | 5904312 | 3261199 |
| compressed_file | 50096 | 50124 | 50100 | 50100 | 50100 | 50100 | 50100 | 50100 | 50100 |
| compressed_repeated | 144224 | 100733 | 50855 | 50175 | 50204 | 50210 | 51342 | 50445 | 50156 |
| cp1251-utf16le | 1554 | 731 | 805 | 711 | 658 | 657 | 850 | 686 | 632 |
| lcet10.txt | 426754 | 147456 | 169411 | 137595 | 124114 | 114049 | 154908 | 133991 | 113416 |
| mapsdatazrh | 285886 | 181438 | 177231 | 169168 | 164621 | 162969 | 181028 | 167912 | 159339 |
| plrabn12.txt | 481861 | 200990 | 222917 | 189962 | 177160 | 163612 | 206088 | 186038 | 163267 |
| quickfox_repeated | 176128 | 1021 | 48 | 48 | 58 | 55 | 89 | 51 | 57 |
| random_chunks | 2704 | 2043 | 2001 | 1940 | 1940 | 2017 | 2104 | 1914 | 1723 |
| random_org_10k.bin | 10000 | 10023 | 10004 | 10004 | 10004 | 10004 | 10004 | 10004 | 10004 |
| zeros | 262144 | 925 | 13 | 13 | 13 | 13 | 47 | 13 | 14 |
| zerosukkanooa | 262263 | 999 | 85 | 81 | 82 | 92 | 126 | 76 | 89 |
| web pages | 6927855 | 1360738 | 1518345 | 1305637 | 1150005 | 1100285 | 1538664 | 1217546 | 1077915 |

What the table says:

- **Level 4 is smaller than gzip on each text**, also smaller than `gzip -9`, and close to the best quality of C.
- **Level 1 is larger than gzip** on text. It is there because it is much faster.
- **Data without repeats** gets a few bytes larger, with every program.
- The levels are close to each other where the data is almost only one long repeat. There, a higher level can even give a few bytes more.

## Times

Ten million bytes of text: the first ones of [enwik8](https://mattmahoney.net/dc/textdata.html), which is a part of Wikipedia. Pharo 14 on Windows, on an Intel Core i7-12700KF. Each time is the best of three.

| Writer | Bytes | Write, ms | Read, ms |
| --- | ---: | ---: | ---: |
| gzip in Pharo | 3757357 | 2842 | 553 |
| Brotli, level 1 | 4178452 | 643 | 269 |
| Brotli, level 2 | 3377173 | 1735 | 220 |
| Brotli, level 3 | 3105528 | 5260 | 225 |
| Brotli, level 4 | 2766451 | 45063 | 198 |
| C, quality 1 | 3945145 | 43 | 30 |
| C, quality 5 | 3199345 | 223 | 24 |
| C, quality 11 | 2737307 | 14533 | 23 |

## Memory

A file whose original has one gigabyte (2^30 bytes) was read as a stream, with a window of 16 MB. The memory of the image grew by 64 MB at most.

## Make them again

The numbers for the files and the pages:

```bash
python checks/pages.py 100 pages.records
python checks/sizes.py make ../reference/source/tests/testdata pages.records originals.records
"$VM" "$IMAGE" eval "BrotliBenchmark writeSizesOf: 'originals.records' to: 'sizes.txt'"
python checks/sizes.py table ../reference/source/tests/testdata pages.records sizes.txt
```

The times for a file of your own, with nothing else running:

```smalltalk
BrotliBenchmark tableFor: 'text' asFileReference.
```
