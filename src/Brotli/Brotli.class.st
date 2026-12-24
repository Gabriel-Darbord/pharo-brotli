"
I read and write the Brotli format (RFC 7932).

	| packed |
	packed := Brotli compress: 'A long page' utf8Encoded.
	(Brotli decompress: packed) utf8Decoded. ""'A long page'""

If the data comes from strangers, say how large the result may be. A few bytes can become gigabytes.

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

	^ BrotliEncoder new
		  writeAll: aByteArray;
		  contents
]

{ #category : 'reading' }
Brotli class >> decompress: aByteArray [
	"Answer the original bytes. Signal a BrotliError if the data is wrong, or if there is something after its end."

	^ (BrotliDecoder onBytes: aByteArray) decompress
]

{ #category : 'reading' }
Brotli class >> decompress: aByteArray maximumSize: anInteger [
	"Signal a BrotliLimitError if the original has more than so many bytes."

	^ (BrotliDecoder onBytes: aByteArray)
		  maximumSize: anInteger;
		  decompress
]
