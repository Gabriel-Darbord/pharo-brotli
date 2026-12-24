Class {
	#name : 'BrotliReadStreamTest',
	#superclass : 'TestCase',
	#category : 'Brotli-Tests-Reading',
	#package : 'Brotli-Tests',
	#tag : 'Reading'
}

{ #category : 'private' }
BrotliReadStreamTest >> assert: aStream signalsAgain: anErrorClass [
	"Whoever reads on after an error gets the same error, and no more bytes."

	| description position |
	description := [
		               [ aStream atEnd ] whileFalse: [ aStream next: 50 ].
		               'There is no error in the data' ]
		               on: anErrorClass
		               do: [ :error | error description ].
	position := aStream position.
	{
		[ aStream next ].
		[ aStream peek ].
		[ aStream atEnd ].
		[ aStream next: 50 ].
		[ aStream readSomeInto: (ByteArray new: 50) startingAt: 1 count: 50 ].
		[ aStream upToEnd ].
		[ aStream checkNothingFollows ] } do: [ :block |
			self
				should: block
				raise: anErrorClass
				whoseDescriptionIncludes: description
				description: 'the same error again' ].
	self assert: aStream position equals: position
]

{ #category : 'private' }
BrotliReadStreamTest >> foxStream [

	^ BrotliReadStream onBytes: 'CxWAVGhlIHF1aWNrIGJyb3duIGZveCBqdW1wcyBvdmVyIHRoZSBsYXp5IGRvZwM=' base64Decoded
]

{ #category : 'private' }
BrotliReadStreamTest >> packedZeros [
	"One command: a zero, and then a copy of all the others from the distance 1. The window has 2^10 bytes."

	| size |
	size := 1 << 24.
	^ BrotliBitWriter new
		  write: 2r0100001 width: 7;
		  write: 2r01 width: 2;
		  "the last block, not empty"write: 2 width: 2;
		  "six digits for the size"write: size - 1 width: 24;
		  write: 0 width: 3;
		  "one block type of each kind"write: 0 width: 2;
		  "no postfix"write: 1 width: 4;
		  "one direct distance"write: 0 width: 2;
		  "the context mode"write: 0 width: 2;
		  "one tree for literals and one for distances"write: 1 width: 4;
		  write: 0 width: 8;
		  "a code with one literal"write: 1 width: 4;
		  write: 384 + 8 + 7 width: 10;
		  "a code with one command"write: 1 width: 4;
		  write: 16 width: 7;
		  "a code with one distance"write: size - 1 - 2118 width: 24;
		  contents
]

{ #category : 'tests' }
BrotliReadStreamTest >> testByteByByte [

	| stream |
	stream := self foxStream.
	self assert: stream isBinary.
	self assert: stream peek equals: $T asciiValue.
	'The quick brown fox jumps over the lazy dog' asByteArray do: [ :byte |
			self deny: stream atEnd.
			self assert: stream peek equals: byte.
			self assert: stream next equals: byte ].
	self assert: stream atEnd.
	self assert: stream position equals: 43.
	self assert: stream peek equals: nil.
	self assert: stream next equals: nil
]

{ #category : 'tests' }
BrotliReadStreamTest >> testCheckNothingFollows [

	| bytes |
	bytes := Brotli compress: 'abc' asByteArray.
	#( 1 100 ) do: [ :pieceSize |
			| stream |
			stream := BrotliReadStream on: bytes readStream pieceSize: pieceSize.
			self assert: stream upToEnd equals: 'abc' asByteArray.
			stream checkNothingFollows.
			stream := BrotliReadStream on: (bytes , #[ 0 ]) readStream pieceSize: pieceSize.
			self assert: stream upToEnd equals: 'abc' asByteArray.
			self should: [ stream checkNothingFollows ] raise: BrotliError ]
]

{ #category : 'tests' }
BrotliReadStreamTest >> testClose [

	| connection stream |
	connection := BrotliTestConnection new.
	stream := BrotliReadStream on: connection.
	self assert: stream wrappedStream identicalTo: connection.
	self deny: stream closed.
	stream close.
	self assert: stream closed
]

{ #category : 'tests' }
BrotliReadStreamTest >> testErrorOfDamagedDataStays [
	"Each bit of the data changes once."

	| bytes |
	bytes := Brotli compress:
		         'The quick brown fox jumps over the lazy dog, and the lazy dog jumps over the quick brown fox' asByteArray.
	0 to: bytes size * 8 - 1 do: [ :bit |
			| damaged isWrong |
			damaged := bytes copy.
			damaged at: bit // 8 + 1 put: ((damaged at: bit // 8 + 1) bitXor: (1 bitShift: bit \\ 8)).
			isWrong := [
				           (BrotliReadStream onBytes: damaged) upToEnd.
				           false ]
				           on: BrotliError
				           do: [ true ].
			isWrong ifTrue: [ self assert: (BrotliReadStream onBytes: damaged) signalsAgain: BrotliError ] ]
]

{ #category : 'tests' }
BrotliReadStreamTest >> testErrorOfTheSourceStays [
	"The source stops in the middle of a number. The part that was read is lost, so more bytes do not help."

	| connection stream |
	connection := BrotliTestConnection new.
	connection nextPutAll: #[ 16r0B 16r02 ].
	stream := BrotliReadStream on: connection pieceSize: 1.
	self
		should: [ stream next ]
		raise: Error
		whoseDescriptionIncludes: 'wait for the other side'
		description: 'the error of the source comes first'.
	connection nextPutAll: #[ 16r80 16r58 16r79 16r7A 16r7A 16r79 3 ].
	self assert: stream signalsAgain: BrotliError
]

{ #category : 'tests' }
BrotliReadStreamTest >> testErrorOfTheSourceStaysInItsHandler [
	"The source stops after each number of bytes, and has the rest as soon as the handler begins. The reader is still in the middle of a step then."

	| original packed |
	original := 'The quick brown fox jumps over the lazy dog, and the lazy dog jumps over the quick brown fox' asByteArray.
	packed := Brotli compress: original.
	0 to: packed size - 1 do: [ :size |
			| connection stream bytes wasStopped |
			connection := BrotliTestConnection new.
			connection nextPutAll: (packed first: size).
			stream := BrotliReadStream on: connection pieceSize: 1.
			bytes := OrderedCollection new.
			wasStopped := [
				              [ stream atEnd ] whileFalse: [ bytes add: stream next ].
				              false ]
				              on: Error
				              do: [
						              connection nextPutAll: (packed allButFirst: size).
						              self assert: stream signalsAgain: BrotliError.
						              true ].
			self assert: wasStopped.
			self assert: bytes asByteArray equals: (original first: bytes size) ]
]

{ #category : 'tests' }
BrotliReadStreamTest >> testErrorStays [
	"The first data once made the second read endless. The second one once gave four more bytes and a normal end."

	#( 'Qh0AAOjJUhWjUBmbYuz2ApJ2wL79B5YF1iVQSNnmKC0U53NeEpHBELivfDps48V17EFDS+JeDKMtoWuKHw4qU96MbP1SUWOFo2WYE4wrDAtpYNNnkI8PICZjfiFtxSCrlAJOALDczQQ='
	   'Qh0AAOjJUhWjUBmbYuz2ApJ2wL79B5YF1iVQitnmKC0U53NeEpHBELivfDps48V17EFDS+JeDKMtoWuKHw4qU96MbP1SUWOFo2WYE4wrDAtpYNNnkI8PICZjfiFtxUGrlAJOALDczQQ=' )
		do: [ :data | self assert: (BrotliReadStream onBytes: data base64Decoded) signalsAgain: BrotliError ]
]

{ #category : 'tests' }
BrotliReadStreamTest >> testFile [

	| file |
	file := FileSystem memory root / 'log.br'.
	file binaryWriteStreamDo: [ :target | target nextPutAll: 'CwKAWHl6enkD' base64Decoded ].
	file binaryReadStreamDo: [ :source | self assert: (BrotliReadStream on: source) upToEnd equals: 'Xyzzy' asByteArray ]
]

{ #category : 'tests' }
BrotliReadStreamTest >> testMaximumSize [

	| stream |
	stream := self foxStream.
	stream maximumSize: 42.
	self assert: stream signalsAgain: BrotliLimitError
]

{ #category : 'tests' }
BrotliReadStreamTest >> testMemoryStaysSmall [
	"The window has 2^10 bytes, and the data has zeros for 2^24 bytes. The stream keeps much less."

	| stream buffer |
	stream := BrotliReadStream onBytes: self packedZeros.
	buffer := ByteArray new: 1000000.
	[ stream atEnd ] whileFalse: [
			stream readInto: buffer startingAt: 1 count: buffer size.
			self assert: (stream instVarNamed: #decoder) capacity < 100000 ].
	self assert: stream position equals: 1 << 24
]

{ #category : 'tests' }
BrotliReadStreamTest >> testNextCount [

	| stream |
	stream := self foxStream.
	self assert: (stream next: 3) equals: 'The' asByteArray.
	stream skip: 1.
	self assert: (stream next: 5) equals: 'quick' asByteArray.
	self assert: (stream next: 100) equals: ' brown fox jumps over the lazy dog' asByteArray.
	self assert: (stream next: 100) equals: #[  ]
]

{ #category : 'tests' }
BrotliReadStreamTest >> testPiecesOfAnySize [

	BrotliReferenceFiles do: [ :packed :original |
		#( 1 2 3 10 100 ) do: [ :size | self assert: (BrotliReadStream on: packed readStream pieceSize: size) upToEnd equals: original ] ]
]

{ #category : 'tests' }
BrotliReadStreamTest >> testReadInto [

	| stream buffer |
	stream := self foxStream.
	buffer := ByteArray new: 50.
	self assert: (stream readInto: buffer startingAt: 11 count: 3) equals: 3.
	self assert: (buffer copyFrom: 10 to: 14) equals: #[ 0 84 104 101 0 ].
	self assert: (stream readInto: buffer startingAt: 1 count: 50) equals: 40
]

{ #category : 'tests' }
BrotliReadStreamTest >> testStopsAfterTheData [
	"With a piece size of 1, what comes after the data stays in the other stream."

	BrotliReferenceFiles do: [ :packed :original |
			| source |
			source := (packed , #[ 1 2 3 ]) readStream.
			self assert: (BrotliReadStream on: source pieceSize: 1) upToEnd equals: original.
			self assert: source upToEnd equals: #[ 1 2 3 ] ]
]

{ #category : 'tests' }
BrotliReadStreamTest >> testTruncated [

	| stream |
	stream := BrotliReadStream onBytes:
		          ('CxWAVGhlIHF1aWNrIGJyb3duIGZveCBqdW1wcyBvdmVyIHRoZSBsYXp5IGRvZwM=' base64Decoded allButLast: 5).
	self assert: stream signalsAgain: BrotliTruncatedError
]

{ #category : 'tests' }
BrotliReadStreamTest >> testWaitsOnlyForWhatItNeeds [
	"A stored block with three bytes gives them before the next block is there."

	| connection stream |
	connection := BrotliTestConnection new.
	connection
		nextPutAll: (BrotliBitWriter new
				 write: 0 width: 1;
				 write: 0 width: 3;
				 write: 2 width: 16;
				 write: 1 width: 1;
				 contents);
		nextPutAll: #[ 7 8 9 ].
	stream := BrotliReadStream on: connection pieceSize: 1.
	self assert: (stream next: 3) equals: #[ 7 8 9 ].
	self assertEmpty: connection.
	connection nextPutAll: #[ 3 ].
	self assert: stream atEnd
]
