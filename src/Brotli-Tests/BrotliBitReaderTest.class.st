Class {
	#name : 'BrotliBitReaderTest',
	#superclass : 'TestCase',
	#category : 'Brotli-Tests-Reading',
	#package : 'Brotli-Tests',
	#tag : 'Reading'
}

{ #category : 'tests' }
BrotliBitReaderTest >> testBitPosition [

	| reader |
	reader := BrotliBitReader onBytes: #[ 1 2 3 4 5 6 7 8 9 ].
	self assert: reader bitPosition equals: 0.
	reader readBits: 3.
	self assert: reader bitPosition equals: 3.
	reader readBits: 32.
	self assert: reader bitPosition equals: 35
]

{ #category : 'tests' }
BrotliBitReaderTest >> testCount [

	| counts |
	counts := #( 1 2 3 4 5 16 17 200 256 ).
	counts do: [ :count |
			| writer |
			writer := BrotliBitWriter new.
			count = 1
				ifTrue: [ writer write: 0 width: 1 ]
				ifFalse: [
						| width |
						width := (count - 1) highBit - 1.
						writer
							write: 1 width: 1;
							write: width width: 3;
							write: count - 1 - (1 << width) width: width ].
			self assert: (BrotliBitReader onBytes: writer contents) readCount equals: count ]
]

{ #category : 'tests' }
BrotliBitReaderTest >> testEndIsAnError [

	| reader |
	reader := BrotliBitReader onBytes: #[ 255 255 ].
	reader readBits: 10.
	self assert: (reader readBits: 6) equals: 63.
	self should: [ reader readBits: 1 ] raise: BrotliTruncatedError
]

{ #category : 'tests' }
BrotliBitReaderTest >> testErrorKnowsItsPlace [

	| reader |
	reader := BrotliBitReader onBytes: #[ 0 0 0 ].
	reader readBits: 11.
	[ reader signalError: 'Wrong' ]
		on: BrotliError
		do: [ :error |
				self assert: error position equals: 1.
				self assert: error bitPosition equals: 11.
				self assert: error description equals: 'Wrong (byte 1, bit 3)' ]
]

{ #category : 'tests' }
BrotliBitReaderTest >> testNumbersOfAllWidths [

	| writer reader |
	writer := BrotliBitWriter new.
	0 to: 32 do: [ :width |
			writer
				write: 1 << width - 1 width: width;
				write: 0 width: 1 ].
	reader := BrotliBitReader onBytes: writer contents.
	0 to: 32 do: [ :width |
			self assert: (reader readBits: width) equals: 1 << width - 1.
			self assert: (reader readBits: 1) equals: 0 ]
]

{ #category : 'tests' }
BrotliBitReaderTest >> testPadding [

	| reader |
	reader := BrotliBitReader onBytes: #[ 2r00000101 2r00001101 ].
	reader
		readBits: 3;
		skipPadding.
	self assert: reader bitPosition equals: 8.
	reader readBits: 3.
	self should: [ reader skipPadding ] raise: BrotliError
]

{ #category : 'tests' }
BrotliBitReaderTest >> testPiecesOfAnySize [

	| bytes |
	bytes := (1 to: 100) asByteArray.
	#( 1 2 3 7 50 1000 ) do: [ :size |
			| reader |
			reader := BrotliBitReader on: bytes readStream pieceSize: size.
			bytes do: [ :byte |
					self assert: (reader readBits: 3) equals: byte \\ 8.
					self assert: (reader readBits: 5) equals: byte // 8 ].
			self should: [ reader readBits: 1 ] raise: BrotliTruncatedError ]
]
