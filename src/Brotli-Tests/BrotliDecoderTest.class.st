Class {
	#name : 'BrotliDecoderTest',
	#superclass : 'TestCase',
	#category : 'Brotli-Tests-Reading',
	#package : 'Brotli-Tests',
	#tag : 'Reading'
}

{ #category : 'private' }
BrotliDecoderTest >> packedCopyOf: count size: size [
	"Answer data with a single command. It has no literals, and copies `count` bytes from the last distance, which is 4 at the beginning. The meta-block says that it has `size` bytes."

	^ BrotliBitWriter new
		  write: 0 width: 1;
		  "the window has 16 bits"write: 2r01 width: 2;
		  "the last block, not empty"write: 0 width: 2;
		  "four digits for the size"write: size - 1 width: 16;
		  write: 0 width: 3;
		  "one block type of each kind"write: 0 width: 6;
		  "no postfix, no direct distances"write: 0 width: 2;
		  "the context mode"write: 0 width: 2;
		  "one tree for literals and one for distances"write: 1 width: 4;
		  write: 65 width: 8;
		  "a code with one literal"write: 1 width: 4;
		  write: count - 2 width: 10;
		  "a code with one command"write: 1 width: 4;
		  write: 0 width: 6;
		  "a code with one distance"contents
]

{ #category : 'tests' }
BrotliDecoderTest >> testBytesAfterTheEnd [

	self should: [ Brotli decompress: #[ 6 0 ] ] raise: BrotliError.
	[ Brotli decompress: #[ 6 0 ] ]
		on: BrotliError
		do: [ :error | self assert: error position equals: 1 ]
]

{ #category : 'tests' }
BrotliDecoderTest >> testDistanceBeforeTheBeginning [
	"One command: no literal, and four bytes from the distance 4, but nothing was written. The distance 4 is then the word number 3 of four letters."

	self assert: (Brotli decompress: (self packedCopyOf: 4 size: 4)) equals: 'left' asByteArray.
	"No word has two letters."
	self should: [ Brotli decompress: (self packedCopyOf: 2 size: 2) ] raise: BrotliError
]

{ #category : 'tests' }
BrotliDecoderTest >> testEveryBeginningIsTruncated [

	BrotliReferenceFiles do: [ :packed :original |
		0 to: packed size - 1 do: [ :size |
		self should: [ Brotli decompress: (packed copyFrom: 1 to: size) ] raise: BrotliTruncatedError ] ]
]

{ #category : 'tests' }
BrotliDecoderTest >> testLargeWindowMustBeAllowed [
	"The second byte says a window of 2^16, and then the data ends with an empty last block."

	| packed |
	packed := BrotliBitWriter new
		          write: 2r00010001 width: 8;
		          write: 16 width: 6;
		          write: 2r11 width: 2;
		          contents.
	self should: [ Brotli decompress: packed ] raise: BrotliError.
	self
		assert: ((BrotliDecoder onBytes: packed)
				 allowsLargeWindow: true;
				 decompress)
		equals: #[  ]
]

{ #category : 'tests' }
BrotliDecoderTest >> testMaximumSize [

	| packed |
	packed := 'W///A2ACIB4LKPd+AA==' base64Decoded.
	self assert: (Brotli decompress: packed maximumSize: 262144) size equals: 262144.
	self should: [ Brotli decompress: packed maximumSize: 262143 ] raise: BrotliLimitError
]

{ #category : 'tests' }
BrotliDecoderTest >> testMetaBlockSizeNeedsTheShortestForm [

	| packed |
	packed := BrotliBitWriter new
		          write: 0 width: 1;
		          "the window"write: 0 width: 1;
		          "not the last block"write: 1 width: 2;
		          "five digits"write: 16r00001 width: 20;
		          write: 1 width: 1;
		          contents.
	self should: [ Brotli decompress: packed , #[ 1 2 3 ] ] raise: BrotliError
]

{ #category : 'tests' }
BrotliDecoderTest >> testReferenceFiles [

	BrotliReferenceFiles do: [ :packed :original | self assert: (Brotli decompress: packed) equals: original ]
]

{ #category : 'tests' }
BrotliDecoderTest >> testWordLongerThanTheMetaBlock [

	self should: [ Brotli decompress: (self packedCopyOf: 4 size: 3) ] raise: BrotliError
]
