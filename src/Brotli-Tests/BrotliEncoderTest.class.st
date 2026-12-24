Class {
	#name : 'BrotliEncoderTest',
	#superclass : 'TestCase',
	#category : 'Brotli-Tests-Writing',
	#package : 'Brotli-Tests',
	#tag : 'Writing'
}

{ #category : 'private' }
BrotliEncoderTest >> assertComesBack: bytes [

	self assert: (Brotli decompress: (Brotli compress: bytes)) equals: bytes
]

{ #category : 'private' }
BrotliEncoderTest >> randomBytes: size [

	| random |
	random := Random seed: size.
	^ (1 to: size) collect: [ :each | (random nextInteger: 256) - 1 ] as: ByteArray
]

{ #category : 'tests' }
BrotliEncoderTest >> testLongLengths [
	"The lengths from which on there is another code for literals and copies."

	#( 129 130 2113 2114 6209 6210 22593 22594 30000 ) do: [ :size |
			| bytes |
			bytes := (self randomBytes: size) collect: [ :each | each bitAnd: 15 ].
			self assertComesBack: bytes , bytes ].
	#( 9 10 133 134 2117 2118 70000 ) do: [ :size | self assertComesBack: (ByteArray new: size + 1 withAll: 7) , #[ 1 2 3 ] ]
]

{ #category : 'tests' }
BrotliEncoderTest >> testRandomDataIsStored [
	"There is nothing to find, so that the result is only a few bytes larger."

	| bytes |
	bytes := self randomBytes: 300000.
	self assert: (Brotli compress: bytes) size < (bytes size + 20).
	self assertComesBack: bytes
]

{ #category : 'tests' }
BrotliEncoderTest >> testReferenceFiles [

	BrotliReferenceFiles do: [ :packed :original | self assertComesBack: original ]
]

{ #category : 'tests' }
BrotliEncoderTest >> testRepeatsAreFound [

	| bytes |
	bytes := self randomBytes: 10000.
	self assert: (Brotli compress: bytes , bytes) size < 10500
]

{ #category : 'tests' }
BrotliEncoderTest >> testSmallData [

	self assert: (Brotli compress: #[  ]) equals: #[ 6 ].
	0 to: 300 do: [ :size | self assertComesBack: (ByteArray new: size withAll: 7) ].
	0 to: 300 do: [ :size | self assertComesBack: ((1 to: size) collect: [ :each | each \\ 256 ] as: ByteArray) ]
]

{ #category : 'tests' }
BrotliEncoderTest >> testWindows [
	"The data is larger than the smaller windows. The place from which the buffer moves is after 1 MB."

	| part bytes |
	part := (self randomBytes: 3000) collect: [ :each | each bitAnd: 63 ].
	bytes := ByteArray streamContents: [ :stream | 1000 timesRepeat: [ stream nextPutAll: part ] ].
	#( 10 11 16 17 18 22 24 ) do: [ :width |
			| encoder packed |
			encoder := BrotliEncoder new.
			encoder
				windowWidth: width;
				nextPutAll: bytes;
				finish.
			packed := encoder contents.
			self assert: (self windowWidthOf: packed) equals: width.
			self assert: (Brotli decompress: packed) equals: bytes ].
	#( 9 25 ) do: [ :width |
			self
				should: [ BrotliEncoder new windowWidth: width ]
				raise: Error
				whoseDescriptionIncludes: 'from 10 to 24'
				description: 'a wrong window' ]
]

{ #category : 'private' }
BrotliEncoderTest >> windowWidthOf: packed [

	| decoder |
	decoder := BrotliDecoder onBytes: packed.
	decoder next.
	^ ((decoder instVarNamed: #windowSize) + 16) highBit - 1
]
