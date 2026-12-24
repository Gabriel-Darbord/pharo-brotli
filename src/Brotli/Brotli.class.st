"
I read and write the Brotli format (RFC 7932).

	| packed |
	packed := Brotli compress: 'A long page' utf8Encoded.
	(Brotli decompress: packed) utf8Decoded. ""'A long page'""

There are four levels, from 1 (fast) to 4 (small). `BrotliEncoder` describes them. Without a level, it is 3.

	Brotli compress: 'A long page' utf8Encoded level: 4.

If the data comes from strangers, say how large the result may be. A few bytes can become gigabytes.

	packed := Brotli compress: (ByteArray new: 1000).
	Brotli decompress: packed maximumSize: 1000000

Wrong data signals a `BrotliError`. For data that does not fit into memory, use `BrotliReadStream` and `BrotliWriteStream`.
"
Class {
	#name : 'Brotli',
	#superclass : 'Object',
	#category : 'Brotli-Base',
	#package : 'Brotli',
	#tag : 'Base'
}

{ #category : 'writing' }
Brotli class >> compress: aByteArray [
	"Answer the bytes in Brotli."

	^ self compress: aByteArray level: BrotliEncoder defaultLevel
]

{ #category : 'writing' }
Brotli class >> compress: aByteArray level: anInteger [
	"From 1, the fastest, to 4, the smallest. See BrotliEncoder."

	^ BrotliEncoder new
		  level: anInteger;
		  writeAll: aByteArray;
		  contents
]

{ #category : 'writing' }
Brotli class >> compress: aByteArray level: anInteger dictionary: aBrotliDictionary [
	"The reader needs the same dictionary."

	^ BrotliEncoder new
		  level: anInteger;
		  dictionary: aBrotliDictionary;
		  writeAll: aByteArray;
		  contents
]

{ #category : 'reading' }
Brotli class >> decompress: aByteArray [
	"Answer the original bytes. Signal a BrotliError if the data is wrong, or if there is something after its end."

	^ (BrotliDecoder onBytes: aByteArray) decompress
]

{ #category : 'reading' }
Brotli class >> decompress: aByteArray dictionary: aBrotliDictionary [
	"Use the same dictionary as the writer. With another one, there is an error or a wrong result."

	^ (BrotliDecoder onBytes: aByteArray)
		  dictionary: aBrotliDictionary;
		  decompress
]

{ #category : 'reading' }
Brotli class >> decompress: aByteArray maximumSize: anInteger [
	"Signal a BrotliLimitError if the original has more than so many bytes."

	^ (BrotliDecoder onBytes: aByteArray)
		  maximumSize: anInteger;
		  decompress
]
